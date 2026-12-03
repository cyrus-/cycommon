open Cycommon_pure

let check_s = Alcotest.(check string)
let check_so = Alcotest.(check (option string))
let check_b = Alcotest.(check bool)

let test_mime () =
  check_s "html" "text/html; charset=utf-8" (Mime.of_path "/x/index.html");
  check_s "js" "application/javascript; charset=utf-8" (Mime.of_path "app.js");
  check_s "mjs" "application/javascript; charset=utf-8" (Mime.of_path "a.mjs");
  check_s "case-insensitive" "image/png" (Mime.of_path "ICON-192.PNG");
  check_s "wasm" "application/wasm" (Mime.of_path "automerge.wasm");
  check_s "manifest" "application/manifest+json; charset=utf-8"
    (Mime.of_path "manifest.webmanifest");
  check_s "json" "application/json; charset=utf-8" (Mime.of_path "snapshot.json");
  check_s "svg" "image/svg+xml" (Mime.of_path "icon.svg");
  check_s "unknown" "application/octet-stream" (Mime.of_path "README");
  check_s "dot only" "application/octet-stream" (Mime.of_path "x.unknownext")

let test_cookie_find () =
  let h = "theme=dark; cocyrus_auth=abc123 ; other=1" in
  check_so "middle" (Some "abc123") (Cookie.find h "cocyrus_auth");
  check_so "first" (Some "dark") (Cookie.find h "theme");
  check_so "missing" None (Cookie.find h "nope");
  check_so "prefix is not a match" None (Cookie.find "cocyrus_auth_x=1" "cocyrus_auth");
  check_so "empty header" None (Cookie.find "" "a");
  check_so "empty value" (Some "") (Cookie.find "a=" "a");
  check_so "value with =" (Some "x=y") (Cookie.find "a=x=y" "a");
  check_so "first wins" (Some "1") (Cookie.find "a=1; a=2" "a")

let test_cookie_set () =
  check_s "session cookie (legacy cocyrus format)"
    "cocyrus_auth=v; HttpOnly; SameSite=Strict; Path=/; Max-Age=31536000"
    (Cookie.set_cookie ~max_age:31536000 ~name:"cocyrus_auth" "v");
  check_s "secure + prefix path"
    "c=v; HttpOnly; SameSite=Strict; Path=/cocyrus; Max-Age=10; Secure"
    (Cookie.set_cookie ~path:"/cocyrus" ~max_age:10 ~secure:true ~name:"c" "v");
  check_s "clear (legacy cocyrus logout format)"
    "cocyrus_auth=; HttpOnly; SameSite=Strict; Path=/; Max-Age=0"
    (Cookie.clear_cookie ~name:"cocyrus_auth" ());
  check_s "lax, not http-only" "c=v; SameSite=Lax; Path=/"
    (Cookie.set_cookie ~http_only:false ~same_site:Lax ~name:"c" "v")

let test_rate_limiter () =
  let rl = Rate_limiter.create ~max_failures:3 ~window_ms:1000.0 () in
  let ip = "1.2.3.4" in
  check_b "fresh" false (Rate_limiter.is_limited rl ~now:0.0 ip);
  Rate_limiter.record_failure rl ~now:0.0 ip;
  Rate_limiter.record_failure rl ~now:100.0 ip;
  check_b "below max" false (Rate_limiter.is_limited rl ~now:200.0 ip);
  Rate_limiter.record_failure rl ~now:300.0 ip;
  check_b "at max" true (Rate_limiter.is_limited rl ~now:400.0 ip);
  check_b "other key unaffected" false (Rate_limiter.is_limited rl ~now:400.0 "5.6.7.8");
  check_b "still limited just before window end" true
    (Rate_limiter.is_limited rl ~now:999.0 ip);
  check_b "window (from first failure) expired" false
    (Rate_limiter.is_limited rl ~now:1000.0 ip);
  (* after expiry the count restarts *)
  Rate_limiter.record_failure rl ~now:1100.0 ip;
  check_b "restarted count" false (Rate_limiter.is_limited rl ~now:1200.0 ip);
  Rate_limiter.record_failure rl ~now:1200.0 ip;
  Rate_limiter.record_failure rl ~now:1300.0 ip;
  check_b "limited again" true (Rate_limiter.is_limited rl ~now:1400.0 ip);
  Rate_limiter.reset rl ip;
  check_b "reset" false (Rate_limiter.is_limited rl ~now:1400.0 ip);
  (* failures straddling a window boundary start a new window *)
  let rl = Rate_limiter.create ~max_failures:2 ~window_ms:1000.0 () in
  Rate_limiter.record_failure rl ~now:0.0 ip;
  Rate_limiter.record_failure rl ~now:1500.0 ip;
  check_b "old failure not counted" false (Rate_limiter.is_limited rl ~now:1600.0 ip);
  let d = Rate_limiter.create () in
  for _ = 1 to 7 do Rate_limiter.record_failure d ~now:0.0 ip done;
  check_b "default: 7 ok" false (Rate_limiter.is_limited d ~now:1.0 ip);
  Rate_limiter.record_failure d ~now:0.0 ip;
  check_b "default: 8 limited" true (Rate_limiter.is_limited d ~now:1.0 ip);
  check_b "default: 15 min window" false (Rate_limiter.is_limited d ~now:900_000.0 ip)

let test_url_path () =
  check_s "strip query" "/api/status" (Url_path.strip_query "/api/status?x=1");
  check_s "strip fragment" "/a" (Url_path.strip_query "/a#b?c");
  let np = Url_path.normalize_prefix in
  check_so "empty" (Some "") (np "");
  check_so "root" (Some "") (np "/");
  check_so "simple" (Some "/cocyrus") (np "/cocyrus");
  check_so "trailing slash" (Some "/cocyrus") (np "/cocyrus/");
  check_so "nested + dup slashes" (Some "/a/b") (np "//a//b/");
  check_so "whitespace" (Some "/x") (np "  /x  ");
  check_so "relative rejected" None (np "cocyrus");
  check_so "dotdot rejected" None (np "/a/../b");
  check_so "dot rejected" None (np "/./a");
  check_so "bad chars rejected" None (np "/a;b");
  check_so "header injection rejected" None (np "/a\r\nSet-Cookie: x");
  check_s "cookie path root" "/" (Url_path.cookie_path ~prefix:"");
  check_s "cookie path prefix" "/cocyrus" (Url_path.cookie_path ~prefix:"/cocyrus");
  check_s "join" "/cocyrus/sync" (Url_path.join_prefix ~prefix:"/cocyrus" "/sync");
  check_s "join root" "/sync" (Url_path.join_prefix ~prefix:"" "sync");
  let sp = Url_path.static_rel_path in
  check_so "index" (Some "index.html") (sp "/");
  check_so "empty" (Some "index.html") (sp "");
  check_so "file" (Some "styles.css") (sp "/styles.css");
  check_so "nested" (Some "a/b.png") (sp "/a/b.png");
  check_so "dot-slash" (Some "x.js") (sp "/./x.js");
  check_so "backslash normalized" (Some "a/b") (sp "/a\\b");
  check_so "traversal" None (sp "/../etc/passwd");
  check_so "encoded-ish traversal" None (sp "/a/..%2f");
  check_so "custom index" (Some "app.html") (sp ~index:"app.html" "/")

let test_list_splice () =
  let module S = List_splice in
  let roundtrip name cur next =
    let cur = Array.of_list cur and next = Array.of_list next in
    let got = match S.compute cur next with None -> cur | Some s -> S.apply cur s in
    Alcotest.(check (array string)) name next got
  in
  Alcotest.(check bool) "equal -> None" true (S.compute [| "a"; "b" |] [| "a"; "b" |] = None);
  (match S.compute [| "a"; "b"; "c" |] [| "a"; "x"; "b"; "c" |] with
  | Some { start = 1; delete_count = 0; insert = [ "x" ] } -> ()
  | _ -> Alcotest.fail "insert in middle should be a single 1-element insertion at 1");
  (match S.compute [| "a"; "b"; "c" |] [| "a"; "c" |] with
  | Some { start = 1; delete_count = 1; insert = [] } -> ()
  | _ -> Alcotest.fail "delete middle");
  (match S.compute [| "a"; "a" |] [| "a"; "a"; "a" |] with
  | Some { delete_count = 0; insert = [ "a" ]; _ } -> ()
  | _ -> Alcotest.fail "repeated elements");
  roundtrip "append" [ "a" ] [ "a"; "b" ];
  roundtrip "prepend" [ "b" ] [ "a"; "b" ];
  roundtrip "replace all" [ "a"; "b" ] [ "c" ];
  roundtrip "to empty" [ "a"; "b" ] [];
  roundtrip "from empty" [] [ "a"; "b" ];
  roundtrip "move" [ "a"; "b"; "c"; "d" ] [ "a"; "c"; "b"; "d" ]

let test_build_version () =
  let t = Build_version.create () in
  let obs v = Build_version.observe t v in
  Alcotest.(check bool) "empty ignored" true (obs "" = `Unchanged);
  Alcotest.(check bool) "first is baseline" true (obs "v1" = `Baseline);
  Alcotest.(check bool) "same" true (obs "v1" = `Unchanged);
  Alcotest.(check bool) "changed" true (obs "v2" = `Changed);
  Alcotest.(check bool) "fires once" true (obs "v3" = `Unchanged);
  let t = Build_version.create ~initial:"v1" () in
  Alcotest.(check bool) "initial counts as loaded" true (Build_version.observe t "v1" = `Unchanged);
  Alcotest.(check bool) "initial then change" true (Build_version.observe t "v2" = `Changed);
  check_s "loaded unchanged after change" "v1" (Build_version.loaded t)


let test_query () =
  check_s "encode" "a%20b%26c%3D%2F~_.-" (Url_path.percent_encode "a b&c=/~_.-");
  check_s "encode utf8" "%C3%A9" (Url_path.percent_encode "\xc3\xa9");
  check_s "decode" "a b&c" (Url_path.percent_decode "a+b%26c");
  check_s "decode no plus" "a+b" (Url_path.percent_decode ~plus_as_space:false "a+b");
  check_s "decode malformed" "100%" (Url_path.percent_decode "100%");
  check_s "decode malformed 2" "%zz" (Url_path.percent_decode "%zz");
  check_s "decode trailing" "x%4" (Url_path.percent_decode "x%4");
  check_s "form" "scope=read%3Aorg%20public_repo&x=" (Url_path.form_encode [ ("scope", "read:org public_repo"); ("x", "") ]);
  check_s "qs" "code=1&state=2" (Url_path.query_string "/cb?code=1&state=2#frag");
  check_s "no qs" "" (Url_path.query_string "/cb");
  check_so "param" (Some "2") (Url_path.query_param "/cb?code=1&state=2" "state");
  check_so "param decoded" (Some "a b") (Url_path.query_param "/x?q=a%20b" "q");
  check_so "missing" None (Url_path.query_param "/x?q=1" "r");
  check_so "flag" (Some "") (Url_path.query_param "/x?flag&q=1" "flag");
  Alcotest.(check (list (pair string string))) "roundtrip"
    [ ("k 1", "v&=?"); ("e", "\xc3\xa9") ]
    (Url_path.parse_query (Url_path.form_encode [ ("k 1", "v&=?"); ("e", "\xc3\xa9") ]))

let () =
  Alcotest.run "cycommon"
    [
      ("mime", [ Alcotest.test_case "of_path" `Quick test_mime ]);
      ( "cookie",
        [
          Alcotest.test_case "find" `Quick test_cookie_find;
          Alcotest.test_case "set_cookie" `Quick test_cookie_set;
        ] );
      ("rate_limiter", [ Alcotest.test_case "window" `Quick test_rate_limiter ]);
      ("url_path", [ Alcotest.test_case "paths" `Quick test_url_path; Alcotest.test_case "query" `Quick test_query ]);
      ("list_splice", [ Alcotest.test_case "splice" `Quick test_list_splice ]);
      ("build_version", [ Alcotest.test_case "observe" `Quick test_build_version ]);
    ]
