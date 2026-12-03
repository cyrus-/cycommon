(* Ergonomic DOM & browser helpers for js_of_ocaml (no app-specific UI). *)

open Js_of_ocaml

let doc = Dom_html.document
let win = Dom_html.window

let now_ms () : float =
  let d = new%js Js.date_now in
  Js.to_float d##getTime

let clear_children (node : #Dom.node Js.t) =
  let rec loop () =
    match Js.Opt.to_option node##.firstChild with
    | None -> ()
    | Some child ->
        ignore (node##removeChild child);
        loop ()
  in
  loop ()

let set_classes (el : #Dom_html.element Js.t) cls =
  el##.className := Js.string cls

let set_attr (el : #Dom_html.element Js.t) k v =
  el##setAttribute (Js.string k) (Js.string v)

let text s = doc##createTextNode (Js.string s)

let append (parent : #Dom.node Js.t) (child : #Dom.node Js.t) =
  Dom.appendChild parent child

let append_all parent children = List.iter (append parent) children

let div ?(cls = "") ?(children = []) () =
  let el = Dom_html.createDiv doc in
  if cls <> "" then set_classes el cls;
  append_all el children;
  el

let span ?(cls = "") ?(txt = "") () =
  let el = Dom_html.createSpan doc in
  if cls <> "" then set_classes el cls;
  if txt <> "" then el##.textContent := Js.some (Js.string txt);
  el

let btn ?(cls = "") ?(title = "") ?(txt = "") ?on_click () =
  let el = Dom_html.createButton ~_type:(Js.string "button") doc in
  if cls <> "" then set_classes el cls;
  if title <> "" then el##.title := Js.string title;
  if txt <> "" then el##.textContent := Js.some (Js.string txt);
  (match on_click with
  | Some f ->
      el##.onclick :=
        Dom_html.handler (fun ev ->
            f ev;
            Js._false)
  | None -> ());
  el

let svg_icon ?(cls = "icon") svg_markup =
  let el = Dom_html.createSpan doc in
  set_classes el cls;
  el##.innerHTML := Js.string svg_markup;
  el

let auto_resize_textarea (ta : Dom_html.textAreaElement Js.t) =
  ta##.style##.height := Js.string "auto";
  let h = ta##.scrollHeight in
  let target = max 24 h in
  ta##.style##.height := Js.string (Printf.sprintf "%dpx" target)

let get_caret (ta : Dom_html.textAreaElement Js.t) : int * int =
  let s : int = Js.Unsafe.get ta (Js.string "selectionStart") in
  let e : int = Js.Unsafe.get ta (Js.string "selectionEnd") in
  (s, e)

let set_caret (ta : Dom_html.textAreaElement Js.t) pos =
  let len = ta##.value##.length in
  let p = max 0 (min len pos) in
  ignore
    (Js.Unsafe.meth_call ta "setSelectionRange"
       [| Js.Unsafe.inject p; Js.Unsafe.inject p |])

let event_key (ev : Dom_html.keyboardEvent Js.t) : string =
  Js.Optdef.case ev##.key (fun () -> "") Js.to_string

let download_text_file ~filename ~mime content =
  let blob_ctor = Js.Unsafe.global##._Blob in
  let parts = Js.array [| Js.string content |] in
  let opts = Js.Unsafe.obj [| ("type", Js.Unsafe.inject (Js.string mime)) |] in
  let blob = Js.Unsafe.new_obj blob_ctor [| Js.Unsafe.inject parts; Js.Unsafe.inject opts |] in
  let url_obj = Js.Unsafe.global##._URL in
  let obj_url : Js.js_string Js.t =
    Js.Unsafe.meth_call url_obj "createObjectURL" [| Js.Unsafe.inject blob |]
  in
  let a = Dom_html.createA doc in
  a##.href := obj_url;
  set_attr a "download" filename;
  a##.style##.display := Js.string "none";
  append doc##.body a;
  ignore (Js.Unsafe.meth_call a "click" [||]);
  Dom.removeChild doc##.body a;
  ignore (Js.Unsafe.meth_call url_obj "revokeObjectURL" [| Js.Unsafe.inject obj_url |])

let trigger_file_upload ~accept ~on_load =
  let input = Dom_html.createInput ~_type:(Js.string "file") doc in
  set_attr input "accept" accept;
  input##.style##.display := Js.string "none";
  input##.onchange :=
    Dom_html.handler (fun _ ->
        let files_opt = Js.Opt.to_option input##.files in
        (match files_opt with
        | Some files when files##.length > 0 -> (
            match Js.Opt.to_option (files##item 0) with
            | Some file ->
                let reader = new%js File.fileReader in
                reader##.onloadend :=
                  Dom.handler (fun _ ->
                      (match Js.Opt.to_option (File.CoerceTo.string reader##.result) with
                      | Some s -> on_load (Js.to_string s)
                      | None -> ());
                      Js._true);
                reader##readAsText file
            | None -> ())
        | _ -> ());
        Dom.removeChild doc##.body input;
        Js._true);
  append doc##.body input;
  ignore (Js.Unsafe.meth_call input "click" [||])

let format_mm_ss total_secs =
  let s = max 0 total_secs in
  Printf.sprintf "%02d:%02d" (s / 60) (s mod 60)

let get_rect (el : #Dom_html.element Js.t) =
  let r = el##getBoundingClientRect in
  (Js.to_float r##.left, Js.to_float r##.top, Js.to_float r##.bottom)

let viewport_size () =
  let w = float_of_int win##.innerWidth in
  let h = float_of_int win##.innerHeight in
  (w, h)

let clear_browser_selection () =
  try
    let sel = Js.Unsafe.meth_call win "getSelection" [||] in
    if Js.Opt.test sel then
      ignore (Js.Unsafe.meth_call sel "removeAllRanges" [||])
  with _ -> ()

let browser_selection_non_empty () =
  try
    let sel = Js.Unsafe.meth_call win "getSelection" [||] in
    if Js.Opt.test sel then
      let s : Js.js_string Js.t = Js.Unsafe.meth_call sel "toString" [||] in
      String.length (Js.to_string s) > 0
    else false
  with _ -> false

let copy_to_clipboard (txt : string) =
  let fallback () =
    try
      let ta = Dom_html.createTextarea doc in
      ta##.value := Js.string txt;
      ta##.style##.position := Js.string "fixed";
      ta##.style##.opacity := Js.string "0";
      append doc##.body ta;
      ta##select;
      ignore
        (Js.Unsafe.meth_call doc "execCommand"
           [| Js.Unsafe.inject (Js.string "copy") |]);
      Dom.removeChild doc##.body ta
    with _ -> ()
  in
  try
    let nav = Js.Unsafe.get win (Js.string "navigator") in
    let clip = Js.Unsafe.get nav (Js.string "clipboard") in
    if Js.Optdef.test clip then
      ignore
        (Js.Unsafe.meth_call clip "writeText"
           [| Js.Unsafe.inject (Js.string txt) |])
    else fallback ()
  with _ -> fallback ()

