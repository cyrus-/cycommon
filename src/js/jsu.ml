(* Small js_of_ocaml helpers that work identically in the browser and in Node. *)

open Js_of_ocaml

let any_of_string (s : string) = Js.Unsafe.inject (Js.string s)

let global_opt (name : string) : Js.Unsafe.any option =
  let v = Js.Unsafe.get Js.Unsafe.global (Js.string name) in
  if Js.Optdef.test v && Js.Opt.test v then Some v else None

let is_present (v : Js.Unsafe.any) = not (Js.Unsafe.equals v Js.null)

let get_string_opt (o : Js.Unsafe.any) (field : string) : string option =
  try
    let v = Js.Unsafe.get o (Js.string field) in
    if is_present v then Some (Js.to_string (Js.Unsafe.coerce v)) else None
  with _ -> None

let json_stringify (v : Js.Unsafe.any) : string =
  let json_obj = Js.Unsafe.get Js.Unsafe.global (Js.string "JSON") in
  let s : Js.js_string Js.t = Js.Unsafe.meth_call json_obj "stringify" [| v |] in
  Js.to_string s

let json_parse (s : string) : Js.Unsafe.any =
  let json_obj = Js.Unsafe.get Js.Unsafe.global (Js.string "JSON") in
  Js.Unsafe.meth_call json_obj "parse" [| any_of_string s |]

let error_message ?(default = "Unknown error") (e : Js.Unsafe.any) : string =
  try
    let m = Js.Unsafe.get e (Js.string "message") in
    if Js.Optdef.test m then Js.to_string (Js.Unsafe.coerce m)
    else Js.to_string (Js.Unsafe.meth_call e "toString" [||])
  with _ -> default

let promise_then (p : Js.Unsafe.any) ~(on_ok : Js.Unsafe.any -> unit)
    ~(on_err : string -> unit) =
  let ok_cb = Js.wrap_callback (fun v -> on_ok v) in
  let err_cb = Js.wrap_callback (fun e -> on_err (error_message e)) in
  ignore
    (Js.Unsafe.meth_call p "then" [| Js.Unsafe.inject ok_cb; Js.Unsafe.inject err_cb |])

let now_ms () : float =
  let date_obj = Js.Unsafe.get Js.Unsafe.global (Js.string "Date") in
  Js.float_of_number (Js.Unsafe.meth_call date_obj "now" [||])

let set_timeout (ms : int) (fn : unit -> unit) : Js.Unsafe.any =
  Js.Unsafe.fun_call
    (Js.Unsafe.get Js.Unsafe.global (Js.string "setTimeout"))
    [| Js.Unsafe.inject (Js.wrap_callback fn); Js.Unsafe.inject ms |]

let clear_timeout (tid : Js.Unsafe.any) =
  ignore
    (Js.Unsafe.fun_call (Js.Unsafe.get Js.Unsafe.global (Js.string "clearTimeout")) [| tid |])

let set_interval (ms : int) (fn : unit -> unit) : Js.Unsafe.any =
  Js.Unsafe.fun_call
    (Js.Unsafe.get Js.Unsafe.global (Js.string "setInterval"))
    [| Js.Unsafe.inject (Js.wrap_callback fn); Js.Unsafe.inject ms |]

let clear_interval (tid : Js.Unsafe.any) =
  ignore
    (Js.Unsafe.fun_call (Js.Unsafe.get Js.Unsafe.global (Js.string "clearInterval")) [| tid |])

let console_call meth (msg : string) =
  let con = Js.Unsafe.get Js.Unsafe.global (Js.string "console") in
  ignore (Js.Unsafe.meth_call con meth [| any_of_string msg |])

let console_log msg = console_call "log" msg
let console_warn msg = console_call "warn" msg
let console_error msg = console_call "error" msg
