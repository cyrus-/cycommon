(** Small js_of_ocaml helpers usable in both the browser and Node. *)

open Js_of_ocaml

val any_of_string : string -> Js.Unsafe.any
val global_opt : string -> Js.Unsafe.any option
(** [globalThis[name]], or [None] if undefined/null. *)

val is_present : Js.Unsafe.any -> bool
(** Neither [undefined] nor [null]. *)

val get_string_opt : Js.Unsafe.any -> string -> string option
(** [o[field]] coerced to a string, if present. *)

val json_stringify : Js.Unsafe.any -> string
val json_parse : string -> Js.Unsafe.any

val error_message : ?default:string -> Js.Unsafe.any -> string
(** [e.message], else [e.toString()], else [default]. *)

val promise_then :
  Js.Unsafe.any -> on_ok:(Js.Unsafe.any -> unit) -> on_err:(string -> unit) -> unit
(** [p.then(on_ok, e => on_err(error_message e))]. *)

val now_ms : unit -> float
(** [Date.now()]. *)

val set_timeout : int -> (unit -> unit) -> Js.Unsafe.any
val clear_timeout : Js.Unsafe.any -> unit
val set_interval : int -> (unit -> unit) -> Js.Unsafe.any
val clear_interval : Js.Unsafe.any -> unit
val console_log : string -> unit
val console_warn : string -> unit
val console_error : string -> unit
