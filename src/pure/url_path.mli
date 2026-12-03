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

(** {2 Query strings and form encoding} *)

val percent_encode : string -> string
(** Percent-encode every byte outside [[A-Za-z0-9-_.~]] (RFC 3986 unreserved),
    so the result is safe as a query-string or form key/value. *)

val percent_decode : ?plus_as_space:bool -> string -> string
(** Decode [%XX] escapes (and ['+'] as a space unless [plus_as_space] is
    false). Malformed escapes are kept literally. *)

val form_encode : (string * string) list -> string
(** [form_encode [("a","1 2"); ("b","x&y")]] is ["a=1%202&b=x%26y"]. *)

val query_string : string -> string
(** The part of a URL after ['?'] and before ['#'] ([""] if none). *)

val parse_query : string -> (string * string) list
(** Decode an [a=1&b=2] query string (order kept; keys without ['='] map to [""]). *)

val query_param : string -> string -> string option
(** [query_param "/cb?code=x&state=y" "state"] is [Some "y"] (first match). *)
