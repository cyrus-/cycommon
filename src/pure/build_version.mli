(** Tracks the build version a client was loaded with, to detect deploys.
    The server reports a version string (e.g. {!Cycommon_node.Static.build_version});
    the client polls it and reloads when it changes. *)

type t

val create : ?initial:string -> unit -> t
(** [initial] is the version the page was loaded with ([""] if unknown). *)

val loaded : t -> string

val observe : t -> string -> [ `Baseline | `Changed | `Unchanged ]
(** Feed a server-reported version. [`Baseline] the first time a non-empty
    version is seen with no initial one; [`Changed] once (only the first
    time) when it differs from the loaded version; [`Unchanged] otherwise
    (including for [""]). *)
