(* Where is this app mounted? Derived from the page's own URL so the same build
   works at "/" and under a reverse-proxy prefix such as "/cocyrus/". *)

open Js_of_ocaml

let url_ctor () = Js.Unsafe.get Js.Unsafe.global (Js.string "URL")

let resolve_against (rel : string) (base : string) : string =
  let u = Js.Unsafe.new_obj (url_ctor ()) [| Js.Unsafe.inject (Js.string rel); Js.Unsafe.inject (Js.string base) |] in
  Js.to_string (Js.Unsafe.get u (Js.string "href"))

let document_url () : string =
  let d = Js.Unsafe.get Js.Unsafe.global (Js.string "document") in
  let b = Js.Unsafe.get d (Js.string "baseURI") in
  if Js.Optdef.test b && Js.Opt.test b then Js.to_string (Js.Unsafe.coerce b)
  else Js.to_string Dom_html.window##.location##.href

let base_url () : string = resolve_against "./" (document_url ())

let base_path () : string =
  let u = Js.Unsafe.new_obj (url_ctor ()) [| Js.Unsafe.inject (Js.string (base_url ())) |] in
  Js.to_string (Js.Unsafe.get u (Js.string "pathname"))

let resolve (rel : string) : string = resolve_against rel (base_url ())

let ws_url (rel : string) : string =
  let http = resolve rel in
  let swap ~from ~into s =
    let fl = String.length from in
    if String.length s >= fl && String.sub s 0 fl = from then
      into ^ String.sub s fl (String.length s - fl)
    else s
  in
  if String.length http >= 6 && String.sub http 0 6 = "https:" then swap ~from:"https:" ~into:"wss:" http
  else swap ~from:"http:" ~into:"ws:" http
