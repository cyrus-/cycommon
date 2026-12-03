(** js_of_ocaml bindings to [@automerge/automerge] and [@automerge/automerge-repo]
    (v1 API: [repo.find] returns a handle synchronously), shared by the browser
    and Node.

    The npm modules are looked up on [globalThis[!vendor_global]]
    (default ["AutomergeVendor"]), an object with fields
    [Automerge] (the [next] API), [Repo], and in the browser also
    [initWasm], [IndexedDBStorageAdapter] and [BrowserWebSocketClientAdapter].
    [js/vendor_browser.mjs] builds the browser object; a Node launcher sets
    [globalThis.AutomergeVendor = { Automerge, Repo }]. *)

open Js_of_ocaml

type repo = Js.Unsafe.any
type doc_handle = Js.Unsafe.any

val vendor_global : string ref
val vendor_opt : unit -> Js.Unsafe.any option
val vendor_exn : unit -> Js.Unsafe.any

val automerge_api : unit -> Js.Unsafe.any
(** The [Automerge] ([next]) namespace. *)

val json_stringify : Js.Unsafe.any -> string
val json_parse : string -> Js.Unsafe.any

val promise_then :
  Js.Unsafe.any -> on_ok:(Js.Unsafe.any -> unit) -> on_err:(string -> unit) -> unit

val init_browser_wasm :
  ?wasm_url:string -> on_ready:(unit -> unit) -> on_err:(string -> unit) -> unit -> unit
(** Browser only: fetch and initialise the Automerge wasm (relative URL,
    default ["automerge.wasm"]). Calls [on_ready] immediately if the vendor
    object has no [initWasm] (Node). *)

val create_repo : storage:Js.Unsafe.any -> network:Js.Unsafe.any list -> repo

val create_browser_idb_storage : string -> Js.Unsafe.any
(** [IndexedDBStorageAdapter(db_name)]. IndexedDB is per-origin, so apps sharing
    an origin (e.g. under different path prefixes) must use distinct names. *)

val create_browser_ws_adapter : string -> Js.Unsafe.any
(** [BrowserWebSocketClientAdapter(ws_url)]; see {!Cycommon_web.App_base.ws_url}. *)

val repo_create : repo -> doc_handle
val repo_find : repo -> string -> doc_handle
val handle_url : doc_handle -> string
val when_ready : doc_handle -> on_ready:(unit -> unit) -> on_err:(string -> unit) -> unit

val on_handle_change : doc_handle -> (unit -> unit) -> unit
(** Fires on local and remote changes. *)

val raw_doc_sync : doc_handle -> Js.Unsafe.any option
(** [handle.docSync()], if loaded. *)

val doc_json : doc_handle -> string option
(** [JSON.stringify(handle.docSync())], for decoding with Yojson. *)

val save_binary : doc_handle -> Js.Unsafe.any option
(** [Automerge.save(doc)] as a [Uint8Array]. *)

val change : doc_handle -> (Js.Unsafe.any -> unit) -> unit
(** [handle.change(d => f d)]: mutate the Automerge proxy [d] in one transaction. *)

val splice_string_list : Js.Unsafe.any -> string list -> unit
(** Inside a change: turn the Automerge list of strings into [next] with one
    minimal splice ({!Cycommon_pure.List_splice}), so concurrent insertions
    merge instead of overwriting. *)

val update_text_path : Js.Unsafe.any -> Js.Unsafe.any -> string array -> string -> unit
(** [update_text_path am d path s]: [am.updateText(d, path, s)]
    (character-level text diff). *)

val update_text : Js.Unsafe.any -> string array -> string -> unit
(** {!update_text_path} with [am = automerge_api ()]. *)
