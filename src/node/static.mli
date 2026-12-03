(** Static file serving. *)

val serve : ?index:string -> app_dir:string -> Http.req -> Http.res -> unit
(** Serve a GET/HEAD for the request's pathname from [app_dir]: ["/"] serves
    [index] (default ["index.html"]); 403 for [".."] or paths escaping
    [app_dir]; 404 if missing (directories included). Content-Type from
    {!Cycommon_pure.Mime}; [Cache-Control: no-store]. Paths are taken
    relative to the app root, so an app mounted under a prefix must sit behind
    a proxy that strips it (see the README). *)

val build_version : app_dir:string -> string list -> string
(** Dash-joined mtimes (whole ms, ["%.0f"], since jsoo [int] is 32-bit) of
    the given files in [app_dir], e.g. ["1764800000000-1764800000123-..."];
    ["0"] for a missing file. Changes whenever a file is redeployed. *)
