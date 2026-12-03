(** Brute-force limiter: after [max_failures] failures for a key within a
    fixed window of [window_ms] (starting at the first failure), the key is
    limited until the window expires. Time is passed in explicitly (ms). *)

type t

val create : ?max_failures:int -> ?window_ms:float -> unit -> t
(** Defaults: 8 failures per 15 minutes. *)

val is_limited : t -> now:float -> string -> bool
val record_failure : t -> now:float -> string -> unit

val reset : t -> string -> unit
(** Forget a key, e.g. after a successful login. *)
