(* Service-worker registration scoped to the app's own directory. *)

open Js_of_ocaml

let container () : Js.Unsafe.any option =
  try
    let nav = Js.Unsafe.get Js.Unsafe.global (Js.string "navigator") in
    if not (Js.Optdef.test nav) then None
    else
      let sw = Js.Unsafe.get nav (Js.string "serviceWorker") in
      if Js.Optdef.test sw then Some sw else None
  with _ -> None

let starts_with ~prefix s =
  let pl = String.length prefix in
  String.length s >= pl && String.sub s 0 pl = prefix

let update_ancestor_registrations () =
  match container () with
  | None -> ()
  | Some sw -> (
      try
        let own_scope = App_base.base_url () in
        let p = Js.Unsafe.meth_call sw "getRegistrations" [||] in
        Cycommon_js.Jsu.promise_then p ~on_err:(fun _ -> ())
          ~on_ok:(fun regs ->
            let regs : Js.Unsafe.any Js.js_array Js.t = Js.Unsafe.coerce regs in
            Array.iter
              (fun reg ->
                match Cycommon_js.Jsu.get_string_opt reg "scope" with
                | Some scope when scope <> own_scope && starts_with ~prefix:scope own_scope ->
                    (try ignore (Js.Unsafe.meth_call reg "update" [||]) with _ -> ())
                | _ -> ())
              (Js.to_array regs))
      with _ -> ())

let register ?(script = "sw.js") ?(update_ancestors = true) () =
  match container () with
  | None -> ()
  | Some sw -> (
      try
        let opts = Js.Unsafe.obj [| ("scope", Js.Unsafe.inject (Js.string "./")) |] in
        let p = Js.Unsafe.meth_call sw "register" [| Js.Unsafe.inject (Js.string script); Js.Unsafe.inject opts |] in
        Cycommon_js.Jsu.promise_then p ~on_ok:(fun _ -> ()) ~on_err:(fun _ -> ());
        if update_ancestors then update_ancestor_registrations ()
      with _ -> ())
