(* js_of_ocaml bindings to @automerge/automerge + @automerge/automerge-repo (v1),
   shared by browser apps and Node daemons. The JS side exposes the npm modules on
   [globalThis[!vendor_global]] (see js/vendor_browser.mjs for the browser bundle;
   a Node launcher sets [{ Automerge, Repo }]). *)

open Js_of_ocaml
module Jsu = Cycommon_js.Jsu

type repo = Js.Unsafe.any
type doc_handle = Js.Unsafe.any

let vendor_global = ref "AutomergeVendor"

let vendor_opt () : Js.Unsafe.any option =
  let v = Js.Unsafe.get Js.Unsafe.global (Js.string !vendor_global) in
  if Js.Optdef.test v then Some v else None

let vendor_exn () =
  match vendor_opt () with
  | Some v -> v
  | None -> failwith (!vendor_global ^ " not loaded on globalThis")

let automerge_api () = Js.Unsafe.get (vendor_exn ()) (Js.string "Automerge")
let json_stringify = Jsu.json_stringify
let json_parse = Jsu.json_parse
let promise_then = Jsu.promise_then

let init_browser_wasm ?(wasm_url = "automerge.wasm") ~on_ready ~on_err () =
  match vendor_opt () with
  | None -> on_err (!vendor_global ^ " unavailable")
  | Some v ->
      let fn = Js.Unsafe.get v (Js.string "initWasm") in
      if Js.Optdef.test fn then
        let p = Js.Unsafe.meth_call v "initWasm" [| Jsu.any_of_string wasm_url |] in
        promise_then p ~on_ok:(fun _ -> on_ready ()) ~on_err
      else on_ready ()

let create_repo ~storage ~network : repo =
  let v = vendor_exn () in
  let repo_ctor = Js.Unsafe.get v (Js.string "Repo") in
  let opts =
    Js.Unsafe.obj
      [| ("storage", storage); ("network", Js.Unsafe.inject (Js.array (Array.of_list network))) |]
  in
  Js.Unsafe.new_obj repo_ctor [| Js.Unsafe.inject opts |]

let create_browser_idb_storage (db_name : string) : Js.Unsafe.any =
  let ctor = Js.Unsafe.get (vendor_exn ()) (Js.string "IndexedDBStorageAdapter") in
  Js.Unsafe.new_obj ctor [| Jsu.any_of_string db_name |]

let create_browser_ws_adapter (ws_url : string) : Js.Unsafe.any =
  let ctor = Js.Unsafe.get (vendor_exn ()) (Js.string "BrowserWebSocketClientAdapter") in
  Js.Unsafe.new_obj ctor [| Jsu.any_of_string ws_url |]

let repo_create (r : repo) : doc_handle = Js.Unsafe.meth_call r "create" [||]

let repo_find (r : repo) (url : string) : doc_handle =
  Js.Unsafe.meth_call r "find" [| Jsu.any_of_string url |]

let handle_url (h : doc_handle) : string =
  let s : Js.js_string Js.t = Js.Unsafe.get h (Js.string "url") in
  Js.to_string s

let when_ready (h : doc_handle) ~on_ready ~on_err =
  let p = Js.Unsafe.meth_call h "whenReady" [||] in
  promise_then p ~on_ok:(fun _ -> on_ready ()) ~on_err

let on_handle_change (h : doc_handle) (cb : unit -> unit) =
  let f = Js.wrap_callback (fun _ -> cb ()) in
  ignore
    (Js.Unsafe.meth_call h "on" [| Jsu.any_of_string "change"; Js.Unsafe.inject f |])

let raw_doc_sync (h : doc_handle) : Js.Unsafe.any option =
  let d = Js.Unsafe.meth_call h "docSync" [||] in
  if Js.Optdef.test d && Js.Opt.test d then Some d else None

let doc_json (h : doc_handle) : string option =
  match raw_doc_sync h with
  | None -> None
  | Some d -> ( try Some (json_stringify d) with _ -> None)

let save_binary (h : doc_handle) : Js.Unsafe.any option =
  match raw_doc_sync h with
  | None -> None
  | Some d -> (
      try Some (Js.Unsafe.meth_call (automerge_api ()) "save" [| d |]) with _ -> None)

let change (h : doc_handle) (f : Js.Unsafe.any -> unit) =
  let cb = Js.wrap_callback (fun d -> f d) in
  ignore (Js.Unsafe.meth_call h "change" [| Js.Unsafe.inject cb |])

let splice_string_list (arr_js : Js.Unsafe.any) (next_ids : string list) =
  let cur_len : int = Js.Unsafe.get arr_js (Js.string "length") in
  let cur =
    Array.init cur_len (fun i ->
        let v : Js.js_string Js.t = Js.Unsafe.get arr_js i in
        Js.to_string v)
  in
  match Cycommon_pure.List_splice.compute cur (Array.of_list next_ids) with
  | None -> ()
  | Some { start; delete_count; insert } ->
      let args =
        Array.of_list
          (Js.Unsafe.inject start :: Js.Unsafe.inject delete_count
          :: List.map Jsu.any_of_string insert)
      in
      ignore (Js.Unsafe.meth_call arr_js "splice" args)

let update_text_path am d (path : string array) (next_str : string) =
  let js_path = Js.array (Array.map Js.string path) in
  ignore
    (Js.Unsafe.meth_call am "updateText"
       [| d; Js.Unsafe.inject js_path; Jsu.any_of_string next_str |])

let update_text d (path : string array) (next_str : string) =
  update_text_path (automerge_api ()) d path next_str
