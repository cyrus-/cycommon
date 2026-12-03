(** URL path helpers (pure). *)

val strip_query : string -> string
(** ["/a/b?x=1#f"] -> ["/a/b"]. *)

val normalize_prefix : string -> string option
(** Sanitize a mount prefix such as an [X-Forwarded-Prefix] header value.
    [""] and ["/"] give [Some ""] (mounted at the root); ["/cocyrus/"] gives
    [Some "/cocyrus"]; anything not starting with ['/'], containing [.] or
    [..] segments, or characters outside [[A-Za-z0-9-_.~/]] gives [None]. *)

val cookie_path : prefix:string -> string
(** Cookie [Path] for a normalized prefix: ["/"] at the root, else the prefix. *)

val join_prefix : prefix:string -> string -> string
(** [join_prefix ~prefix:"/cocyrus" "/sync"] is ["/cocyrus/sync"];
    [join_prefix ~prefix:"" "sync"] is ["/sync"]. *)

val static_rel_path : ?index:string -> string -> string option
(** Map a request pathname to a file path relative to the static root:
    ["/"] -> [index] (default ["index.html"]); leading ["/"] and ["./"] are
    stripped and backslashes become slashes. [None] (forbidden) if the path
    contains [".."] or NUL. No percent-decoding is done. *)
