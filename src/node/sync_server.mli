(** automerge-repo sync server for a Node daemon. *)

type t

val create : storage_dir:string -> t
(** A [Repo] with [NodeFSStorageAdapter(storage_dir)] and a
    [NodeWSServerAdapter] over a [noServer] [WebSocketServer]. Call {!attach}
    to accept connections. *)

val repo : t -> Cycommon_automerge.repo
val client_count : t -> int

val on_connection : t -> (Http.req -> Js_of_ocaml.Js.Unsafe.any -> unit) -> unit
(** Called for each accepted WebSocket ([ws] from the "ws" package) with the
    upgrade request, e.g. to remember which session opened it so it can be
    closed ([ws.close()]) when that session ends. *)

val attach : t -> Http.server -> path:string -> is_authorized:(Http.req -> bool) -> unit
(** Handle HTTP upgrades whose URL is [path] (optionally with a query string),
    after checking [is_authorized] (401 and close otherwise). Upgrades to any
    other URL are destroyed. [path] is as seen by the daemon, i.e. after a
    reverse proxy has stripped its mount prefix (normally ["/sync"]). *)
