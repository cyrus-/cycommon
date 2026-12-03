(* Node-side tests (run with node by dune). Failures exit non-zero. *)

open Js_of_ocaml
module N = Cycommon_node.Node_ffi
module Http = Cycommon_node.Http
module Client = Cycommon_node.Http_client

let failures = ref 0
let pending = ref 0

let check name cond =
  if cond then print_endline ("ok   " ^ name)
  else (
    incr failures;
    print_endline ("FAIL " ^ name))

let require m = Js.Unsafe.fun_call (Js.Unsafe.js_expr "require") [| Js.Unsafe.inject (Js.string m) |]

let () =
  Js.Unsafe.set Js.Unsafe.global (Js.string "CycommonNodeDeps")
    (Js.Unsafe.obj
       [|
         ("fs", require "fs");
         ("path", require "path");
         ("http", require "http");
         ("os", require "os");
         ("crypto", require "crypto");
       |])

let finish () =
  decr pending;
  if !pending = 0 then
    if !failures > 0 then (
      print_endline (Printf.sprintf "%d failure(s)" !failures);
      N.process_exit 1)
    else N.process_exit 0

let test_random_hex () =
  let a = N.random_hex 16 and b = N.random_hex 16 in
  check "random_hex length" (String.length a = 32);
  check "random_hex distinct" (a <> b);
  check "random_hex is hex" (String.for_all (function '0' .. '9' | 'a' .. 'f' -> true | _ -> false) a)

let test_write_mode () =
  let dir =
    Js.to_string
      (Js.Unsafe.meth_call (N.fs_mod ()) "mkdtempSync"
         [| Js.Unsafe.inject (Js.string (N.path_join [ Js.to_string (Js.Unsafe.meth_call (N.os_mod ()) "tmpdir" [||]); "cycommon-" ])) |])
  in
  let p = N.path_join [ dir; "secret.json" ] in
  N.write_file_atomic_utf8 ~mode:0o600 p "{\"k\":\"\xc3\xa9\"}";
  let st = Js.Unsafe.meth_call (N.fs_mod ()) "statSync" [| Js.Unsafe.inject (Js.string p) |] in
  let mode : int = Js.Unsafe.get st (Js.string "mode") in
  check "write mode 600" (mode land 0o777 = 0o600);
  check "write content utf8" (N.read_file_utf8 p = Some "{\"k\":\"\xc3\xa9\"}");
  N.write_file_atomic_utf8 p "plain";
  check "rewrite without mode" (N.read_file_utf8 p = Some "plain");
  ignore
    (Js.Unsafe.meth_call (N.fs_mod ()) "rmSync"
       [| Js.Unsafe.inject (Js.string dir); Js.Unsafe.inject (Js.Unsafe.obj [| ("recursive", Js.Unsafe.inject Js._true) |]) |])

(* A fake request: an EventEmitter emitting the bytes of "é" split across chunks. *)
let test_read_body_split_utf8 () =
  let events = require "events" in
  let emitter () = Js.Unsafe.new_obj (Js.Unsafe.get events (Js.string "EventEmitter")) [||] in
  let buffer = Js.Unsafe.get Js.Unsafe.global (Js.string "Buffer") in
  let bytes l = Js.Unsafe.meth_call buffer "from" [| Js.Unsafe.inject (Js.array (Array.of_list l)) |] in
  let req = emitter () in
  let got = ref None in
  Http.read_body req (fun s -> got := Some s);
  let emit ev arg = ignore (Js.Unsafe.meth_call req "emit" [| Js.Unsafe.inject (Js.string ev); arg |]) in
  emit "data" (bytes [ 0x61; 0xc3 ]);
  emit "data" (bytes [ 0xa9; 0x62 ]);
  emit "end" (Js.Unsafe.inject Js.undefined);
  check "read_body joins split utf8" (!got = Some "a\xc3\xa9b");
  let req2 = emitter () in
  let res2 = ref `None in
  Http.read_body_limited ~max_bytes:3 req2 (function
    | Ok s -> res2 := `Ok s
    | Error `Too_large -> res2 := `Too_large);
  let emit2 ev arg = ignore (Js.Unsafe.meth_call req2 "emit" [| Js.Unsafe.inject (Js.string ev); arg |]) in
  emit2 "data" (bytes [ 1; 2 ]);
  emit2 "data" (bytes [ 3; 4 ]);
  emit2 "end" (Js.Unsafe.inject Js.undefined);
  check "read_body_limited too large" (!res2 = `Too_large)

let test_http_client () =
  incr pending;
  let server =
    Http.create_server (fun req res ->
        match Http.pathname req with
        | "/redirect" -> Http.send_redirect res "/echo?from=redirect"
        | _ ->
            Http.read_body req (fun body ->
                Http.send_json res 201
                  ~extra_headers:[ ("ETag", "\"v1\"") ]
                  (`Assoc
                    [
                      ("method", `String (Http.method_ req));
                      ("url", `String (Http.url req));
                      ("x", `String (Http.header req "x-test"));
                      ("body", `String body);
                    ])))
  in
  Http.listen server ~host:"127.0.0.1" ~port:0 (fun () ->
      let port : int = Js.Unsafe.get (Js.Unsafe.meth_call server "address" [||]) (Js.string "port") in
      let base = Printf.sprintf "http://127.0.0.1:%d" port in
      Client.request ~method_:"POST" ~headers:[ ("X-Test", "hi") ] ~body:"\xc3\xa9" (base ^ "/echo?q=1")
        (fun r ->
          (match r with
          | Error e -> check ("client request: " ^ e) false
          | Ok r ->
              check "client status" (r.status = 201);
              check "client header lookup" (Client.header r "ETag" = Some "\"v1\"");
              check "client body"
                (r.body = "{\"method\":\"POST\",\"url\":\"/echo?q=1\",\"x\":\"hi\",\"body\":\"\xc3\xa9\"}"));
          Client.request (base ^ "/redirect") (fun r ->
              (match r with
              | Ok r -> check "redirect followed"
                    (r.status = 201
                    && try ignore (Str_find.find r.body "from=redirect"); true with Not_found -> false)
              | Error e -> check ("redirect: " ^ e) false);
              Client.request ~timeout_ms:500 "http://10.255.255.1:9/" (fun r ->
                  check "unroutable gives Error" (Result.is_error r);
                  ignore (Js.Unsafe.meth_call server "close" [||]);
                  finish ()))))

let () =
  incr pending;
  test_random_hex ();
  test_write_mode ();
  test_read_body_split_utf8 ();
  test_http_client ();
  finish ()
