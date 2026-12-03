(** Service-worker registration for apps that may be mounted under a prefix. *)

val register : ?script:string -> ?update_ancestors:bool -> unit -> unit
(** Register [script] (default ["sw.js"], relative to the page) with scope
    ["./"], i.e. the app's own directory. Errors are ignored.

    With [update_ancestors] (default [true]) it also calls [update()] on any
    existing registration whose scope strictly contains ours (e.g. a stale
    root-scope worker from before the app moved under ["/myapp/"]). Browsers
    only update-check the registration that controls a navigation, so this
    is what lets a server-side kill-switch at [/sw.js] take effect for users
    who now only visit [/myapp/]. *)

val update_ancestor_registrations : unit -> unit
