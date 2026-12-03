(* automerge-repo sync server: NodeFS storage + WebSocket server adapter, with
   the upgrade gated by an authorization check. *)

open Js_of_ocaml
module Am = Cycommon_automerge

type t = { repo : Am.repo; wss : Js.Unsafe.any }

let create ~storage_dir =
  let wss = Node_ffi.create_wss () in
  let ws_adapter = Node_ffi.create_ws_server_adapter wss in
  let storage = Node_ffi.create_nodefs_storage storage_dir in
  let repo = Am.create_repo ~storage ~network:[ ws_adapter ] in
  { repo; wss }

let repo t = t.repo
let client_count t = Node_ffi.wss_client_count t.wss

let on_connection t (f : Http.req -> Js.Unsafe.any -> unit) =
  ignore
    (Js.Unsafe.meth_call t.wss "on"
       [|
         Js.Unsafe.inject (Js.string "connection");
         Js.Unsafe.inject (Js.wrap_callback (fun ws req -> f req ws));
       |])

let path_matches ~path url =
  let pl = String.length path in
  url = path || (String.length url > pl && String.sub url 0 (pl + 1) = path ^ "?")

let reject_socket socket status_line =
  ignore
    (Js.Unsafe.meth_call socket "write"
       [| Js.Unsafe.inject (Js.string ("HTTP/1.1 " ^ status_line ^ "\r\nConnection: close\r\n\r\n")) |]);
  ignore (Js.Unsafe.meth_call socket "destroy" [||])

let attach t (server : Http.server) ~path ~(is_authorized : Http.req -> bool) =
  ignore
    (Js.Unsafe.meth_call server "on"
       [|
         Js.Unsafe.inject (Js.string "upgrade");
         Js.Unsafe.inject
           (Js.wrap_callback (fun req socket head ->
                if path_matches ~path (Http.url req) then
                  if not (is_authorized req) then reject_socket socket "401 Unauthorized"
                  else
                    ignore
                      (Js.Unsafe.meth_call t.wss "handleUpgrade"
                         [|
                           req;
                           socket;
                           head;
                           Js.Unsafe.inject
                             (Js.wrap_callback (fun ws ->
                                  ignore
                                    (Js.Unsafe.meth_call t.wss "emit"
                                       [| Js.Unsafe.inject (Js.string "connection"); ws; req |])));
                         |])
                else ignore (Js.Unsafe.meth_call socket "destroy" [||])));
       |])
