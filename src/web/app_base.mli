(** The app's mount point, derived from the page URL (no build-time config).

    Serve the app's [index.html] at its mount directory (["/"] or
    ["/myapp/"], with the trailing slash) and use only relative URLs; then
    the same build works at the root and behind a prefix-stripping reverse
    proxy. *)

val base_url : unit -> string
(** Absolute URL of the directory containing the page, e.g.
    ["https://host/cocyrus/"] for [https://host/cocyrus/] or
    [https://host/cocyrus/index.html]. *)

val base_path : unit -> string
(** Path part of {!base_url}, e.g. ["/cocyrus/"] or ["/"]. *)

val resolve : string -> string
(** [resolve "api/status"] is ["https://host/cocyrus/api/status"]. *)

val ws_url : string -> string
(** [ws_url "sync"] is ["wss://host/cocyrus/sync"] ([ws:] for [http:] pages). *)
