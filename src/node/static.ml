(* Static file serving from an app directory. *)

let is_within ~root target =
  let rl = String.length root in
  target = root
  || (String.length target > rl
     && String.sub target 0 rl = root
     && (target.[rl] = '/' || target.[rl] = '\\'))

let serve ?(index = "index.html") ~app_dir (req : Http.req) (res : Http.res) =
  let method_ = Http.method_ req in
  match Cycommon_pure.Url_path.static_rel_path ~index (Http.pathname req) with
  | None -> Http.send_text res 403 "text/plain" "Forbidden"
  | Some rel ->
      let target = Node_ffi.path_resolve [ app_dir; rel ] in
      let root = Node_ffi.path_resolve [ app_dir ] in
      if not (is_within ~root target) then Http.send_text res 403 "text/plain" "Forbidden"
      else (
        match Node_ffi.read_file_buffer target with
        | Some buf ->
            let ct = Cycommon_pure.Mime.of_path target in
            if method_ = "HEAD" then Http.send_text res 200 ct ""
            else Http.send_buffer res 200 ct buf
        | None -> Http.send_text res 404 "text/plain" "Not found")

let build_version ~app_dir (files : string list) : string =
  String.concat "-"
    (List.map
       (fun f ->
         string_of_int (int_of_float (Node_ffi.file_mtime_ms (Node_ffi.path_join [ app_dir; f ]))))
       files)
