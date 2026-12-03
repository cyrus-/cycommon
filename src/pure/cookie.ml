(* Cookie header parsing and Set-Cookie construction. *)

let find (cookie_header : string) (name : string) : string option =
  let prefix = name ^ "=" in
  let plen = String.length prefix in
  List.find_map
    (fun part ->
      let t = String.trim part in
      if String.length t >= plen && String.sub t 0 plen = prefix then
        Some (String.trim (String.sub t plen (String.length t - plen)))
      else None)
    (String.split_on_char ';' cookie_header)

type same_site = Strict | Lax | No_restriction

let set_cookie ?(http_only = true) ?(same_site = Strict) ?(path = "/")
    ?max_age ?(secure = false) ~name value =
  let attrs =
    List.concat
      [
        [ name ^ "=" ^ value ];
        (if http_only then [ "HttpOnly" ] else []);
        [
          (match same_site with
          | Strict -> "SameSite=Strict"
          | Lax -> "SameSite=Lax"
          | No_restriction -> "SameSite=None");
        ];
        [ "Path=" ^ path ];
        (match max_age with Some n -> [ "Max-Age=" ^ string_of_int n ] | None -> []);
        (if secure then [ "Secure" ] else []);
      ]
  in
  String.concat "; " attrs

let clear_cookie ?(same_site = Strict) ?(path = "/") ~name () =
  set_cookie ~same_site ~path ~max_age:0 ~name ""
