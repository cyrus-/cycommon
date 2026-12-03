(* Reload the page once the user has been idle briefly (used when the server
   reports a new build). *)

open Js_of_ocaml

let reload () = Dom_html.window##.location##reload

let rec reload_when_idle ?(quiet_ms = 900.0) ~(last_activity_ms : unit -> float) () =
  let since = Html.now_ms () -. last_activity_ms () in
  let delay = if since < 1000.0 then 1000.0 else 350.0 in
  ignore
    (Dom_html.window##setTimeout
       (Js.wrap_callback (fun () ->
            if Html.now_ms () -. last_activity_ms () < quiet_ms then
              reload_when_idle ~quiet_ms ~last_activity_ms ()
            else reload ()))
       (Js.number_of_float delay))
