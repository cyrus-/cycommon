(** Outgoing HTTP(S) requests from Node, via the global [fetch] (Node >= 18).
    No npm dependency. *)

type response = {
  status : int;
  headers : (string * string) list;  (** lower-case names *)
  body : string;
}

val header : response -> string -> string option
(** Response header by (case-insensitive) name. *)

val request :
  ?method_:string ->
  ?headers:(string * string) list ->
  ?body:string ->
  ?timeout_ms:int ->
  string ->
  ((response, string) result -> unit) ->
  unit
(** [request url cb] calls [cb (Ok response)] for any HTTP status (including
    304), or [cb (Error msg)] on a network error or after [timeout_ms]
    (default 30 s). Redirects are followed (fetch's default). *)
