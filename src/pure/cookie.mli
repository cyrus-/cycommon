(** Cookies: parse a [Cookie:] request header and build [Set-Cookie:] values. *)

val find : string -> string -> string option
(** [find cookie_header name] is the (trimmed) value of the first cookie
    called [name] in a [Cookie:] header such as ["a=1; b=2"]. *)

type same_site = Strict | Lax | No_restriction

val set_cookie :
  ?http_only:bool ->
  ?same_site:same_site ->
  ?path:string ->
  ?max_age:int ->
  ?secure:bool ->
  name:string ->
  string ->
  string
(** [set_cookie ~name value] renders a [Set-Cookie] header value with
    attributes in a fixed order:
    [name=value; HttpOnly; SameSite=Strict; Path=/; Max-Age=N; Secure].
    Defaults: [http_only = true], [same_site = Strict], [path = "/"],
    no [Max-Age], [secure = false]. *)

val clear_cookie : ?same_site:same_site -> ?path:string -> name:string -> unit -> string
(** A [Set-Cookie] value that deletes [name] at [path] ([Max-Age=0]). *)
