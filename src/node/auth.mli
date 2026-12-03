(** Shared-secret token auth for a single-user daemon.

    - [POST login] with JSON [{"token": "..."}]: on success sets an
      [HttpOnly; SameSite=Strict] session cookie whose value is
      [HMAC-SHA256(token, session_label)] (so it survives restarts and is
      invalidated by changing the token). [Secure] is added when
      [force_secure_cookie] or [X-Forwarded-Proto: https]. The cookie [Path]
      is the trusted [X-Forwarded-Prefix] (see {!Http.forwarded_prefix}),
      else ["/"].
    - Requests are authorized by that cookie or [Authorization: Bearer <token>].
    - Failed logins are rate limited per {!Http.client_ip}
      (default 8 per 15 min -> HTTP 429).
    - With an empty token, auth is disabled and everything is authorized. *)

type t

val create :
  ?cookie_name:string ->
  ?session_label:string ->
  ?force_secure_cookie:bool ->
  ?max_age:int ->
  ?max_failures:int ->
  ?window_ms:float ->
  token:string ->
  unit ->
  t
(** Defaults: cookie ["cycommon_auth"], label ["cycommon-session-v1"],
    max-age one year. Give each app its own [cookie_name]: cookies are
    per-host, not per-port. *)

val enabled : t -> bool
val is_authorized : t -> Http.req -> bool

val send_unauthorized : Http.res -> unit
(** 401 [{"ok":false,"authRequired":true}]. *)

val handle_login : t -> Http.req -> Http.res -> unit
(** 200 [{"ok":true}] (+ cookie) / 401 [{"ok":false,"error":"Invalid access token"}]
    / 429 when rate limited. Always 200 when auth is disabled. *)

val handle_logout : t -> Http.req -> Http.res -> unit
(** Clears the cookie at the request's cookie path (and at ["/"] when mounted
    under a prefix, to drop cookies from a pre-prefix deployment). *)

val cookie_path : Http.req -> string
