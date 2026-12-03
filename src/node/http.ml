(* Node http request/response helpers. *)

open Js_of_ocaml
module Jsu = Cycommon_js.Jsu

type req = Js.Unsafe.any
type res = Js.Unsafe.any
type server = Js.Unsafe.any

let method_ (req : req) =
  String.uppercase_ascii (Js.to_string (Js.Unsafe.get req (Js.string "method")))

let url (req : req) = Js.to_string (Js.Unsafe.get req (Js.string "url"))
let pathname req = Cycommon_pure.Url_path.strip_query (url req)

let header (req : req) (name_lc : string) : string =
  try
    let hdrs = Js.Unsafe.get req (Js.string "headers") in
    let v = Js.Unsafe.get hdrs (Js.string name_lc) in
    if Js.Optdef.test v && Js.Opt.test v then Js.to_string (Js.Unsafe.coerce v) else ""
  with _ -> ""

let remote_address (req : req) : string option =
  try
    let sock = Js.Unsafe.get req (Js.string "socket") in
    Jsu.get_string_opt sock "remoteAddress"
  with _ -> None

let is_loopback_address = function
  | "127.0.0.1" | "::1" | "::ffff:127.0.0.1" -> true
  | _ -> false

let is_loopback req =
  match remote_address req with Some a -> is_loopback_address a | None -> false

let client_ip (req : req) : string =
  let xri = String.trim (header req "x-real-ip") in
  if xri <> "" then xri
  else
    let xff = String.trim (header req "x-forwarded-for") in
    if xff <> "" then
      match String.split_on_char ',' xff with first :: _ -> String.trim first | [] -> "unknown"
    else Option.value (remote_address req) ~default:"unknown"

let forwarded_prefix (req : req) : string =
  if not (is_loopback req) then ""
  else
    match Cycommon_pure.Url_path.normalize_prefix (header req "x-forwarded-prefix") with
    | Some p -> p
    | None -> ""

let is_https req = String.lowercase_ascii (header req "x-forwarded-proto") = "https"

(* Group repeated header names (e.g. several Set-Cookie) into JS arrays. *)
let headers_obj (hdrs : (string * string) list) : Js.Unsafe.any =
  let keys =
    List.fold_left (fun acc (k, _) -> if List.mem k acc then acc else acc @ [ k ]) [] hdrs
  in
  Js.Unsafe.obj
    (Array.of_list
       (List.map
          (fun k ->
            match List.filter_map (fun (k', v) -> if k' = k then Some v else None) hdrs with
            | [ v ] -> (k, Jsu.any_of_string v)
            | vs -> (k, Js.Unsafe.inject (Js.array (Array.of_list (List.map Js.string vs)))))
          keys))

let write_head (res : res) status hdrs =
  ignore
    (Js.Unsafe.meth_call res "writeHead"
       [| Js.Unsafe.inject status; Js.Unsafe.inject (headers_obj hdrs) |])

let end_with (res : res) (body : Js.Unsafe.any) =
  ignore (Js.Unsafe.meth_call res "end" [| body |])

let send_json ?(extra_headers = []) res status (json : Yojson.Safe.t) =
  write_head res status
    ([
       ("Content-Type", "application/json; charset=utf-8");
       ("Cache-Control", "no-store");
     ]
    @ extra_headers);
  end_with res (Jsu.any_of_string (Yojson.Safe.to_string json))

let send_text ?(cache_control = "no-cache") res status content_type body =
  write_head res status [ ("Content-Type", content_type); ("Cache-Control", cache_control) ];
  end_with res (Jsu.any_of_string body)

let send_buffer ?(cache_control = "no-store") res status content_type buf =
  write_head res status [ ("Content-Type", content_type); ("Cache-Control", cache_control) ];
  end_with res buf

let send_redirect ?(extra_headers = []) (res : res) ?(status = 302) (location : string) =
  write_head res status
    ([ ("Location", location); ("Cache-Control", "no-store"); ("Content-Length", "0") ]
    @ extra_headers);
  end_with res (Jsu.any_of_string "")

(* Collect raw Buffers and decode once at the end, so a multi-byte UTF-8
   character split across two chunks is not mangled. *)
let read_body_limited ?(max_bytes = 10 * 1024 * 1024) (req : req)
    (cb : (string, [ `Too_large ]) result -> unit) =
  let chunks : Js.Unsafe.any list ref = ref [] in
  let size = ref 0 in
  let over = ref false in
  ignore
    (Js.Unsafe.meth_call req "on"
       [|
         Jsu.any_of_string "data";
         Js.Unsafe.inject
           (Js.wrap_callback (fun (chunk : Js.Unsafe.any) ->
                if not !over then (
                  size := !size + (Js.Unsafe.get chunk (Js.string "length") : int);
                  if !size > max_bytes then (
                    over := true;
                    chunks := [];
                    cb (Error `Too_large))
                  else chunks := chunk :: !chunks)));
       |]);
  ignore
    (Js.Unsafe.meth_call req "on"
       [|
         Jsu.any_of_string "end";
         Js.Unsafe.inject
           (Js.wrap_callback (fun () ->
                if not !over then
                  let buffer = Js.Unsafe.get Js.Unsafe.global (Js.string "Buffer") in
                  let all =
                    Js.Unsafe.meth_call buffer "concat"
                      [| Js.Unsafe.inject (Js.array (Array.of_list (List.rev !chunks))) |]
                  in
                  let s : Js.js_string Js.t =
                    Js.Unsafe.meth_call all "toString" [| Jsu.any_of_string "utf8" |]
                  in
                  cb (Ok (Js.to_string s))));
       |])

let read_body (req : req) (cb : string -> unit) =
  read_body_limited req (function Ok s -> cb s | Error `Too_large -> ())

let create_server (handler : req -> res -> unit) : server =
  Js.Unsafe.meth_call (Node_ffi.http_mod ()) "createServer"
    [| Js.Unsafe.inject (Js.wrap_callback (fun req res -> handler req res)) |]

let listen (server : server) ~host ~port (on_listening : unit -> unit) =
  ignore
    (Js.Unsafe.meth_call server "listen"
       [|
         Js.Unsafe.inject port;
         Jsu.any_of_string host;
         Js.Unsafe.inject (Js.wrap_callback on_listening);
       |])
