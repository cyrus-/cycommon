(* Client-side tracker for "server has a new build -> reload". *)

type t = { mutable loaded : string; mutable fired : bool }

let create ?(initial = "") () = { loaded = initial; fired = false }
let loaded t = t.loaded

let observe t (server : string) =
  if server = "" then `Unchanged
  else if t.loaded = "" then (
    t.loaded <- server;
    `Baseline)
  else if server <> t.loaded && not t.fired then (
    t.fired <- true;
    `Changed)
  else `Unchanged
