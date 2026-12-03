(** Minimal list diff as one [Array.prototype.splice]: trim the common prefix
    and suffix, delete the middle of the old list and insert the middle of the
    new one. Used so concurrent sibling insertions merge as CRDT list ops
    instead of whole-list overwrites. *)

type 'a t = { start : int; delete_count : int; insert : 'a list }

val compute : ?equal:('a -> 'a -> bool) -> 'a array -> 'a array -> 'a t option
(** [None] when the arrays are equal. *)

val apply : 'a array -> 'a t -> 'a array
(** Reference semantics: [apply cur (compute cur next)] = [next]. *)
