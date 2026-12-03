(** Node [http] request/response helpers. *)

open Js_of_ocaml

type req = Js.Unsafe.any
type res = Js.Unsafe.any
type server = Js.Unsafe.any

val method_ : req -> string
(** Upper-cased. *)

val url : req -> string
(** Raw request target, e.g. ["/api/status?x=1"]. *)

val pathname : req -> string
(** {!url} without query/fragment. *)

val header : req -> string -> string
(** Header by lower-case name; [""] if absent. *)

val remote_address : req -> string option
val is_loopback_address : string -> bool
val is_loopback : req -> bool
(** The TCP peer is 127.0.0.1 / ::1 (i.e. a local reverse proxy or browser). *)

val client_ip : req -> string
(** [X-Real-IP], else first [X-Forwarded-For], else the socket address.
    Only meaningful when the server listens on loopback behind a proxy that
    sets these headers. *)

val forwarded_prefix : req -> string
(** The mount prefix from [X-Forwarded-Prefix] (normalized, e.g. ["/cocyrus"]),
    trusted only from a loopback peer; [""] otherwise or when absent/invalid. *)

val is_https : req -> bool
(** [X-Forwarded-Proto: https]. *)

val write_head : res -> int -> (string * string) list -> unit
(** Repeated header names (e.g. [Set-Cookie]) are sent as multiple headers. *)

val send_json : ?extra_headers:(string * string) list -> res -> int -> Yojson.Safe.t -> unit
(** JSON body, [Cache-Control: no-store]. *)

val send_text : ?cache_control:string -> res -> int -> string -> string -> unit
(** [send_text res status content_type body]; default [no-cache]. *)

val send_buffer : ?cache_control:string -> res -> int -> string -> Js.Unsafe.any -> unit
(** Send a Node [Buffer]; default [no-store]. *)

val read_body : req -> (string -> unit) -> unit
(** Accumulate the UTF-8 request body. *)

val create_server : (req -> res -> unit) -> server
val listen : server -> host:string -> port:int -> (unit -> unit) -> unit
