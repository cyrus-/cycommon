(** DOM builders and small browser helpers (no app-specific UI). *)

open Js_of_ocaml

val doc : Dom_html.document Js.t
val win : Dom_html.window Js.t

val now_ms : unit -> float
(** [Date.now()]. *)

(** {2 Building elements} *)

val clear_children : #Dom.node Js.t -> unit
val set_classes : #Dom_html.element Js.t -> string -> unit
(** Replace [className]. *)

val set_attr : #Dom_html.element Js.t -> string -> string -> unit
val text : string -> Dom.text Js.t
val append : #Dom.node Js.t -> #Dom.node Js.t -> unit
val append_all : #Dom.node Js.t -> #Dom.node Js.t list -> unit

val div : ?cls:string -> ?children:#Dom.node Js.t list -> unit -> Dom_html.divElement Js.t
val span : ?cls:string -> ?txt:string -> unit -> Dom_html.element Js.t

val btn :
  ?cls:string ->
  ?title:string ->
  ?txt:string ->
  ?on_click:(Dom_html.mouseEvent Js.t -> unit) ->
  unit ->
  Dom_html.buttonElement Js.t
(** [<button type="button">]; the default
    action of a click is prevented after [on_click]. *)

val svg_icon : ?cls:string -> string -> Dom_html.element Js.t
(** A [<span class=cls>] (default ["icon"]) whose innerHTML is the given SVG markup. *)

(** {2 Text inputs & events} *)

val auto_resize_textarea : Dom_html.textAreaElement Js.t -> unit
(** Grow/shrink a textarea to its content (min 24px). *)

val get_caret : Dom_html.textAreaElement Js.t -> int * int
(** [(selectionStart, selectionEnd)]. *)

val set_caret : Dom_html.textAreaElement Js.t -> int -> unit
val event_key : Dom_html.keyboardEvent Js.t -> string
(** [ev.key], or [""]. *)

(** {2 Files, clipboard, geometry, selection} *)

val download_text_file : filename:string -> mime:string -> string -> unit
val trigger_file_upload : accept:string -> on_load:(string -> unit) -> unit
(** Open a file picker and read the chosen file as text. *)

val copy_to_clipboard : string -> unit
(** [navigator.clipboard.writeText], falling back to [execCommand("copy")]. *)

val format_mm_ss : int -> string
(** Seconds as ["MM:SS"] (clamped at 0). *)

val get_rect : #Dom_html.element Js.t -> float * float * float
(** [(left, top, bottom)] of the bounding client rect. *)

val viewport_size : unit -> float * float
val clear_browser_selection : unit -> unit
val browser_selection_non_empty : unit -> bool
