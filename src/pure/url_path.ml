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

(* Query strings and form encoding (application/x-www-form-urlencoded). *)

let is_unreserved c =
  match c with
  | 'a' .. 'z' | 'A' .. 'Z' | '0' .. '9' | '-' | '_' | '.' | '~' -> true
  | _ -> false

let percent_encode (s : string) : string =
  let b = Buffer.create (String.length s * 3) in
  String.iter
    (fun c ->
      if is_unreserved c then Buffer.add_char b c
      else Buffer.add_string b (Printf.sprintf "%%%02X" (Char.code c)))
    s;
  Buffer.contents b

let hex_val c =
  match c with
  | '0' .. '9' -> Some (Char.code c - 48)
  | 'a' .. 'f' -> Some (Char.code c - 87)
  | 'A' .. 'F' -> Some (Char.code c - 55)
  | _ -> None

let percent_decode ?(plus_as_space = true) (s : string) : string =
  let n = String.length s in
  let b = Buffer.create n in
  let rec go i =
    if i >= n then ()
    else
      match s.[i] with
      | '+' when plus_as_space ->
          Buffer.add_char b ' ';
          go (i + 1)
      | '%' when i + 2 < n -> (
          match (hex_val s.[i + 1], hex_val s.[i + 2]) with
          | Some h, Some l ->
              Buffer.add_char b (Char.chr ((h * 16) + l));
              go (i + 3)
          | _ ->
              Buffer.add_char b '%';
              go (i + 1))
      | c ->
          Buffer.add_char b c;
          go (i + 1)
  in
  go 0;
  Buffer.contents b

let form_encode (params : (string * string) list) : string =
  String.concat "&"
    (List.map (fun (k, v) -> percent_encode k ^ "=" ^ percent_encode v) params)

let query_string (raw_url : string) : string =
  let no_frag =
    match String.index_opt raw_url '#' with
    | Some i -> String.sub raw_url 0 i
    | None -> raw_url
  in
  match String.index_opt no_frag '?' with
  | Some i -> String.sub no_frag (i + 1) (String.length no_frag - i - 1)
  | None -> ""

let parse_query (qs : string) : (string * string) list =
  String.split_on_char '&' qs
  |> List.filter (fun p -> p <> "")
  |> List.map (fun p ->
         match String.index_opt p '=' with
         | Some i ->
             ( percent_decode (String.sub p 0 i),
               percent_decode (String.sub p (i + 1) (String.length p - i - 1)) )
         | None -> (percent_decode p, ""))

let query_param (raw_url : string) (name : string) : string option =
  List.assoc_opt name (parse_query (query_string raw_url))
