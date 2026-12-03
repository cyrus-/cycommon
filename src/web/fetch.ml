(* window.fetch returning (status, body text). *)

open Js_of_ocaml
module Jsu = Cycommon_js.Jsu

let text ?(method_ = "GET") ?body ?(headers = []) (url : string)
    (cb : (int * string, string) result -> unit) =
  try
    let hdrs =
      (match body with Some _ -> [ ("Content-Type", "application/json") ] | None -> [])
      @ headers
    in
    let opts_fields =
      [
        ("method", Jsu.any_of_string method_);
        ("credentials", Jsu.any_of_string "same-origin");
      ]
      @ (if hdrs = [] then []
         else
           [
             ( "headers",
               Js.Unsafe.inject
                 (Js.Unsafe.obj
                    (Array.of_list (List.map (fun (k, v) -> (k, Jsu.any_of_string v)) hdrs))) );
           ])
      @ match body with Some b -> [ ("body", Jsu.any_of_string b) ] | None -> []
    in
    let p =
      Js.Unsafe.fun_call
        (Js.Unsafe.get Js.Unsafe.global (Js.string "fetch"))
        [| Jsu.any_of_string url; Js.Unsafe.inject (Js.Unsafe.obj (Array.of_list opts_fields)) |]
    in
    Jsu.promise_then p
      ~on_ok:(fun resp ->
        let status : int = Js.Unsafe.get resp (Js.string "status") in
        let tp = Js.Unsafe.meth_call resp "text" [||] in
        Jsu.promise_then tp
          ~on_ok:(fun txt -> cb (Ok (status, Js.to_string (Js.Unsafe.coerce txt))))
          ~on_err:(fun e -> cb (Error e)))
      ~on_err:(fun e -> cb (Error e))
  with _ -> cb (Error "fetch unavailable")

