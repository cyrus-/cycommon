(** Deploy-triggered reloads. Pair with {!Cycommon_pure.Build_version} on the
    client and {!Cycommon_node.Static.build_version} on the server. *)

val reload : unit -> unit

val reload_when_idle : ?quiet_ms:float -> last_activity_ms:(unit -> float) -> unit -> unit
(** Reload once [now - last_activity_ms () >= quiet_ms] (default 900 ms),
    re-checking after 1 s (if active within the last second) or 350 ms. *)
