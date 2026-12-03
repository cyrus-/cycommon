(* Single shared-secret token auth: POST login -> HMAC session cookie, or
   Authorization: Bearer <token>. Per-IP rate limiting on failed logins. *)

module Cookie = Cycommon_pure.Cookie

type t = {
  enabled : bool;
  cookie_name : string;
  expected_token_hash : string;
  expected_cookie_val : string;
  force_secure_cookie : bool;
  max_age : int;
  limiter : Cycommon_pure.Rate_limiter.t;
}

let create ?(cookie_name = "cycommon_auth") ?(session_label = "cycommon-session-v1")
    ?(force_secure_cookie = false) ?(max_age = 31_536_000) ?max_failures ?window_ms
    ~token () =
  let token = String.trim token in
  let enabled = token <> "" in
  {
    enabled;
    cookie_name;
    expected_token_hash = (if enabled then Node_ffi.sha256_hex token else "");
    expected_cookie_val =
      (if enabled then Node_ffi.hmac_sha256_hex ~key:token ~msg:session_label else "");
    force_secure_cookie;
    max_age;
    limiter = Cycommon_pure.Rate_limiter.create ?max_failures ?window_ms ();
  }

let enabled t = t.enabled

let token_matches t cand =
  cand <> "" && Node_ffi.timing_safe_equal_hex (Node_ffi.sha256_hex cand) t.expected_token_hash

let bearer_token (req : Http.req) : string option =
  let auth_hdr = String.trim (Http.header req "authorization") in
  let alen = String.length auth_hdr in
  if alen > 7 && String.lowercase_ascii (String.sub auth_hdr 0 7) = "bearer " then
    Some (String.trim (String.sub auth_hdr 7 (alen - 7)))
  else None

let is_authorized t (req : Http.req) =
  if not t.enabled then true
  else
    let cookie_ok =
      match Cookie.find (Http.header req "cookie") t.cookie_name with
      | Some v -> Node_ffi.timing_safe_equal_hex v t.expected_cookie_val
      | None -> false
    in
    cookie_ok
    ||
    match bearer_token req with
    | Some cand -> Node_ffi.timing_safe_equal_hex (Node_ffi.sha256_hex cand) t.expected_token_hash
    | None -> false

let cookie_path req = Cycommon_pure.Url_path.cookie_path ~prefix:(Http.forwarded_prefix req)

let session_cookie t req =
  Cookie.set_cookie ~path:(cookie_path req) ~max_age:t.max_age
    ~secure:(t.force_secure_cookie || Http.is_https req)
    ~name:t.cookie_name t.expected_cookie_val

let send_unauthorized res =
  Http.send_json res 401 (`Assoc [ ("ok", `Bool false); ("authRequired", `Bool true) ])

let token_of_body body =
  try
    match Yojson.Safe.from_string body with
    | `Assoc fields -> (
        match List.assoc_opt "token" fields with Some (`String s) -> String.trim s | _ -> "")
    | _ -> ""
  with _ -> ""

let handle_login t (req : Http.req) (res : Http.res) =
  if not t.enabled then Http.send_json res 200 (`Assoc [ ("ok", `Bool true) ])
  else
    let ip = Http.client_ip req in
    if Cycommon_pure.Rate_limiter.is_limited t.limiter ~now:(Node_ffi.now_ms ()) ip then
      Http.send_json res 429
        (`Assoc
          [
            ("ok", `Bool false);
            ("error", `String "Too many failed login attempts. Try again in 15 minutes.");
          ])
    else
      Http.read_body req (fun body ->
          if token_matches t (token_of_body body) then (
            Cycommon_pure.Rate_limiter.reset t.limiter ip;
            Http.send_json
              ~extra_headers:[ ("Set-Cookie", session_cookie t req) ]
              res 200
              (`Assoc [ ("ok", `Bool true) ]))
          else (
            Cycommon_pure.Rate_limiter.record_failure t.limiter ~now:(Node_ffi.now_ms ()) ip;
            Http.send_json res 401
              (`Assoc [ ("ok", `Bool false); ("error", `String "Invalid access token") ])))

let handle_logout t (req : Http.req) (res : Http.res) =
  let path = cookie_path req in
  let clears =
    Cookie.clear_cookie ~path ~name:t.cookie_name ()
    :: (if path <> "/" then [ Cookie.clear_cookie ~path:"/" ~name:t.cookie_name () ] else [])
  in
  Http.send_json
    ~extra_headers:(List.map (fun c -> ("Set-Cookie", c)) clears)
    res 200
    (`Assoc [ ("ok", `Bool true) ])
