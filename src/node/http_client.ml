(* Outgoing HTTP via Node's global fetch. *)

open Js_of_ocaml
module Jsu = Cycommon_js.Jsu

type response = { status : int; headers : (string * string) list; body : string }

let header (r : response) name = List.assoc_opt (String.lowercase_ascii name) r.headers

let request ?(method_ = "GET") ?(headers = []) ?body ?(timeout_ms = 30_000) url cb =
  let fetch = Js.Unsafe.get Js.Unsafe.global (Js.string "fetch") in
  if not (Js.Optdef.test fetch) then cb (Error "global fetch unavailable (Node >= 18 required)")
  else
    let done_ = ref false in
    let finish r =
      if not !done_ then (
        done_ := true;
        cb r)
    in
    let hdrs =
      Js.Unsafe.obj (Array.of_list (List.map (fun (k, v) -> (k, Jsu.any_of_string v)) headers))
    in
    let abort_ctor = Js.Unsafe.get Js.Unsafe.global (Js.string "AbortController") in
    let controller = Js.Unsafe.new_obj abort_ctor [||] in
    let timer =
      Jsu.set_timeout timeout_ms (fun () ->
          ignore (Js.Unsafe.meth_call controller "abort" [||]);
          finish (Error (Printf.sprintf "timeout after %d ms" timeout_ms)))
    in
    let fields =
      [
        ("method", Jsu.any_of_string method_);
        ("headers", Js.Unsafe.inject hdrs);
        ("signal", Js.Unsafe.get controller (Js.string "signal"));
      ]
      @ match body with Some b -> [ ("body", Jsu.any_of_string b) ] | None -> []
    in
    let p =
      Js.Unsafe.fun_call fetch
        [| Jsu.any_of_string url; Js.Unsafe.inject (Js.Unsafe.obj (Array.of_list fields)) |]
    in
    Jsu.promise_then p
      ~on_err:(fun e ->
        Jsu.clear_timeout timer;
        finish (Error e))
      ~on_ok:(fun resp ->
        let status : int = Js.Unsafe.get resp (Js.string "status") in
        let hs = ref [] in
        let h = Js.Unsafe.get resp (Js.string "headers") in
        ignore
          (Js.Unsafe.meth_call h "forEach"
             [|
               Js.Unsafe.inject
                 (Js.wrap_callback (fun (v : Js.js_string Js.t) (k : Js.js_string Js.t) ->
                      hs := (String.lowercase_ascii (Js.to_string k), Js.to_string v) :: !hs));
             |]);
        let headers = List.rev !hs in
        Jsu.promise_then
          (Js.Unsafe.meth_call resp "text" [||])
          ~on_err:(fun e ->
            Jsu.clear_timeout timer;
            finish (Error e))
          ~on_ok:(fun txt ->
            Jsu.clear_timeout timer;
            let body = Js.to_string (Js.Unsafe.coerce txt : Js.js_string Js.t) in
            finish (Ok { status; headers; body })))
