(* Fixed-window failure counter per key (e.g. client IP), with an injected clock. *)

type t = {
  max_failures : int;
  window_ms : float;
  failures : (string, int * float) Hashtbl.t;  (* key -> (count, window start) *)
}

let create ?(max_failures = 8) ?(window_ms = 900_000.0) () =
  { max_failures; window_ms; failures = Hashtbl.create 32 }

let is_limited t ~now key =
  match Hashtbl.find_opt t.failures key with
  | Some (cnt, started) when now -. started < t.window_ms && cnt >= t.max_failures
    ->
      true
  | Some (_, started) when now -. started >= t.window_ms ->
      Hashtbl.remove t.failures key;
      false
  | _ -> false

let record_failure t ~now key =
  match Hashtbl.find_opt t.failures key with
  | Some (cnt, started) when now -. started < t.window_ms ->
      Hashtbl.replace t.failures key (cnt + 1, started)
  | _ -> Hashtbl.replace t.failures key (1, now)

let reset t key = Hashtbl.remove t.failures key
