(** Content types for static files. *)

val of_path : string -> string
(** [of_path "dir/app.js"] is ["application/javascript; charset=utf-8"].
    Matching is by case-insensitive extension; unknown extensions give
    ["application/octet-stream"]. *)
