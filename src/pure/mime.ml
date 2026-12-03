(* Content-Type for a static file path, chosen by (case-insensitive) extension. *)

let ends_with_ci ~suffix s =
  let s = String.lowercase_ascii s in
  let sl = String.length s and pl = String.length suffix in
  sl >= pl && String.sub s (sl - pl) pl = suffix

let table =
  [
    (".html", "text/html; charset=utf-8");
    (".js", "application/javascript; charset=utf-8");
    (".mjs", "application/javascript; charset=utf-8");
    (".css", "text/css; charset=utf-8");
    (".wasm", "application/wasm");
    (".json", "application/json; charset=utf-8");
    (".webmanifest", "application/manifest+json; charset=utf-8");
    (".svg", "image/svg+xml");
    (".png", "image/png");
    (".jpg", "image/jpeg");
    (".jpeg", "image/jpeg");
    (".ico", "image/x-icon");
    (".woff2", "font/woff2");
    (".txt", "text/plain; charset=utf-8");
    (".map", "application/json; charset=utf-8");
  ]

let default = "application/octet-stream"

let of_path (p : string) : string =
  match List.find_opt (fun (suffix, _) -> ends_with_ci ~suffix p) table with
  | Some (_, ct) -> ct
  | None -> default
