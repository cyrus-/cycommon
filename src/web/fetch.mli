(** [window.fetch] with same-origin credentials. *)

val text :
  ?method_:string ->
  ?body:string ->
  ?headers:(string * string) list ->
  string ->
  ((int * string, string) result -> unit) ->
  unit
(** [text url cb] calls [cb (Ok (status, body))] for any HTTP status, or
    [cb (Error msg)] on network failure. A [body] is sent with
    [Content-Type: application/json]. Relative URLs (["api/status"]) resolve
    against the page, which is what makes an app work under any mount
    prefix; see {!App_base}. *)
