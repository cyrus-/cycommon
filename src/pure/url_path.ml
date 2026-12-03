(* URL path helpers shared by the daemon (prefix-aware serving) and tests. *)

let strip_query (raw_url : string) : string =
  let cut c s = match String.index_opt s c with Some i -> String.sub s 0 i | None -> s in
  cut '?' (cut '#' raw_url)

let is_prefix_char c =
  match c with
  | 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-' | '_' | '.' | '/' | '~' -> true
  | _ -> false

let normalize_prefix (raw : string) : string option =
  let s = String.trim raw in
  if s = "" || s = "/" then Some ""
  else if s.[0] <> '/' then None
  else if not (String.for_all is_prefix_char s) then None
  else
    let segs = String.split_on_char '/' s |> List.filter (fun x -> x <> "") in
    if List.exists (fun x -> x = "." || x = "..") segs then None
    else if segs = [] then Some ""
    else Some ("/" ^ String.concat "/" segs)

let cookie_path ~prefix = if prefix = "" then "/" else prefix

let join_prefix ~prefix (path : string) =
  let path = if path <> "" && path.[0] = '/' then path else "/" ^ path in
  prefix ^ path

let strip_leading (s : string) : string =
  let s = String.map (fun c -> if c = '\\' then '/' else c) (String.trim s) in
  let rec go s =
    let n = String.length s in
    if n >= 2 && String.sub s 0 2 = "./" then go (String.sub s 2 (n - 2))
    else if n >= 1 && s.[0] = '/' then go (String.sub s 1 (n - 1))
    else s
  in
  go s

let contains_sub ~sub s =
  let n = String.length s and m = String.length sub in
  let rec at i = i + m <= n && (String.sub s i m = sub || at (i + 1)) in
  m = 0 || at 0

let static_rel_path ?(index = "index.html") (pathname : string) : string option =
  if pathname = "/" || pathname = "" then Some index
  else
    let rel = strip_leading pathname in
    if contains_sub ~sub:".." rel || String.contains rel '\000' then None
    else if rel = "" then Some index
    else Some rel
