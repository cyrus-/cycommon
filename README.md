# cycommon

Shared OCaml / `js_of_ocaml` plumbing for small local-first web apps built on
[Automerge](https://automerge.org/): a browser UI and a Node daemon, both
written in OCaml and compiled to JS, syncing an Automerge document over a
WebSocket, served at the root of a host or under a reverse-proxy path prefix.

Extracted from [cocyrus](https://github.com/cyrus-/cocyrus). Used as a git
submodule (no opam release).

## Libraries

| dune library | Runs in | Modules |
|---|---|---|
| `cycommon.pure` | anywhere (no JS) | `Mime`, `Cookie`, `Rate_limiter`, `Url_path`, `List_splice`, `Build_version` |
| `cycommon.js` | browser + Node | `Jsu` (globals, JSON, promises, timers, console) |
| `cycommon.automerge` | browser + Node | `Cycommon_automerge` (Repo, handles, change, text/list updates) |
| `cycommon.node` | Node | `Node_ffi`, `Http`, `Http_client`, `Static`, `Auth`, `Sync_server` |
| `cycommon.web` | browser | `Html`, `Fetch`, `App_base`, `Service_worker`, `Live_reload` |

Every module has an `.mli` with doc comments; read those for exact signatures.
Summary:

- **`Cycommon_pure`** (tested with alcotest in `test/`)
  - `Mime.of_path : string -> string`
  - `Cookie.find : header -> name -> string option`, `Cookie.set_cookie ?http_only ?same_site ?path ?max_age ?secure ~name value`, `Cookie.clear_cookie`
  - `Rate_limiter.{create ?max_failures ?window_ms (), is_limited t ~now key, record_failure t ~now key, reset t key}` (fixed window from first failure; default 8 per 15 min)
  - `Url_path.{strip_query, normalize_prefix, cookie_path ~prefix, join_prefix ~prefix p, static_rel_path ?index p}`, plus query strings: `percent_encode`, `percent_decode`, `form_encode`, `query_string`, `parse_query`, `query_param url name`
  - `List_splice.{compute ?equal cur next, apply}`: the minimal single splice between two arrays
  - `Build_version.{create ?initial (), observe t v -> [`Baseline | `Changed | `Unchanged], loaded}`
- **`Cycommon_js.Jsu`**: `global_opt`, `is_present`, `get_string_opt`, `json_stringify`, `json_parse`, `error_message`, `promise_then p ~on_ok ~on_err`, `now_ms`, `set_timeout`/`clear_timeout`/`set_interval`/`clear_interval`, `console_log`/`console_warn`/`console_error`.
- **`Cycommon_automerge`** (automerge-repo **v1**: `repo.find` is synchronous)
  - types `repo`, `doc_handle` (both `Js.Unsafe.any`); `vendor_global : string ref` (default `"AutomergeVendor"`)
  - `create_repo ~storage ~network`, `repo_create`, `repo_find`, `handle_url`, `when_ready h ~on_ready ~on_err`, `on_handle_change h cb`
  - `raw_doc_sync h`, `doc_json h` (JSON string, decode with Yojson), `save_binary h`
  - `change h (fun d -> ...)`; inside a change: `update_text d path s` (character-level), `splice_string_list arr next` (minimal list splice so concurrent inserts merge)
  - browser only: `init_browser_wasm ?wasm_url ~on_ready ~on_err ()`, `create_browser_idb_storage db_name`, `create_browser_ws_adapter ws_url`
- **`Cycommon_node`**
  - `Node_ffi`: env (`env_opt`, `env_default`, `env_int`), files (`read_file_utf8`, `write_file_atomic_utf8 ?mode`, `chmod`, `mkdir_p`, `list_files_recursive`, ...), paths, crypto (`sha256_hex`, `hmac_sha256_hex`, `timing_safe_equal_hex`, `random_hex`), `exec_file`, `watch_dir` (chokidar), signals, `log_info`/`log_err` with `log_tag : string ref`, NodeFS/WS adapter constructors. `deps_global : string ref` (default `"CycommonNodeDeps"`).
  - `Http`: `create_server`, `listen`, `method_`, `pathname`, `header`, `client_ip`, `is_loopback`, `forwarded_prefix` (trusted `X-Forwarded-Prefix`), `is_https`, `send_json ?extra_headers`, `send_text`, `send_buffer`, `send_redirect`, `read_body` / `read_body_limited ?max_bytes` (UTF-8 decoded once, so split multi-byte characters survive). Repeated header names (several `Set-Cookie`) are supported.
  - `Http_client.request ?method_ ?headers ?body ?timeout_ms url cb`: outgoing requests via Node's global `fetch` (`{status; headers; body}` for any status, incl. 304)
  - `Static.serve ?index ~app_dir req res` (GET/HEAD, traversal-safe) and `Static.build_version ~app_dir files`
  - `Auth`: `create ?cookie_name ?session_label ?force_secure_cookie ?max_age ?max_failures ?window_ms ~token ()`, `enabled`, `is_authorized t req` (cookie or `Bearer`), `handle_login`, `handle_logout`, `send_unauthorized`. Empty token = auth off.
  - `Sync_server`: `create ~storage_dir`, `repo`, `client_count`, `attach t server ~path ~is_authorized` (WebSocket upgrade gated by auth), `on_connection t f` (e.g. to close a session's sockets when it ends)
- **`Cycommon_web`**
  - `Html`: `div`, `span`, `btn`, `text`, `append`, `set_attr`, `svg_icon`, `clear_children`, textarea caret helpers, `download_text_file`, `trigger_file_upload`, `copy_to_clipboard`, ...
  - `Fetch.text ?method_ ?body ?headers url cb` (`cb (Ok (status, body))` for any status)
  - `App_base.{base_url, base_path, resolve, ws_url}`: where the app is mounted, from the page URL
  - `Service_worker.register ?script ?update_ancestors ()` (scope `./`)
  - `Live_reload.reload_when_idle ~last_activity_ms ()`

## JS side

The OCaml code reads npm modules from globals that a small JS launcher sets.

**Browser.** `js/vendor_browser.mjs` puts `{ initWasm, Automerge, Repo,
IndexedDBStorageAdapter, BrowserWebSocketClientAdapter }` on
`globalThis.AutomergeVendor`. Bundle it (and copy the wasm) from the app's own
build script, passing the app's esbuild and `node_modules` (cycommon has no
`package.json` of its own):

```js
import * as esbuild from "esbuild";
import { buildBrowserVendor } from "../vendor/cycommon/js/build_vendor.mjs";
await buildBrowserVendor({ esbuild, nodeModules: path.join(here, "node_modules"), outDir: webDir });
// -> webDir/automerge_vendor.js + webDir/automerge.wasm
```

Load `automerge_vendor.js` with a `<script>` before the jsoo bundle.

**Node.** The daemon's ESM launcher sets two globals, then `require`s the
jsoo output (keep the launcher in the app so it deploys with its
`node_modules`):

```js
import { next as Automerge } from "@automerge/automerge";
import { Repo } from "@automerge/automerge-repo";
import { NodeFSStorageAdapter } from "@automerge/automerge-repo-storage-nodefs";
import { NodeWSServerAdapter } from "@automerge/automerge-repo-network-websocket";
import { WebSocketServer } from "ws";
import chokidar from "chokidar";
import * as fs from "node:fs"; import * as path from "node:path"; import * as http from "node:http";
import * as os from "node:os"; import * as crypto from "node:crypto";
import { execFile } from "node:child_process";
import { createRequire } from "node:module";

globalThis.AutomergeVendor = { Automerge, Repo };
globalThis.CycommonNodeDeps = { repoRoot, NodeFSStorageAdapter, NodeWSServerAdapter,
  WebSocketServer, chokidar, fs, path, http, os, crypto, execFile };
createRequire(import.meta.url)("./daemon.bc.js");
```

npm packages expected (versions as tested): `@automerge/automerge` ^2.2.8,
`@automerge/automerge-repo` ^1.2.1, `@automerge/automerge-repo-network-websocket`,
`@automerge/automerge-repo-storage-indexeddb`, `@automerge/automerge-repo-storage-nodefs`
(all ^1.2.1), `ws` ^8, `chokidar` ^4, and `esbuild` (dev).

## Serving under a path prefix

The same build runs at `http://localhost:PORT/` and at `https://host/myapp/`:

- **Daemon**: serves the app, `/api/*` and the WebSocket at its own root.
  Paths it matches never include the prefix.
- **Reverse proxy** strips the prefix and passes it on:

  ```nginx
  location = /myapp { return 301 /myapp/; }
  location = /myapp/sync {                      # WebSocket
      proxy_pass http://127.0.0.1:4343/sync;
      proxy_http_version 1.1;
      proxy_set_header Upgrade $http_upgrade;
      proxy_set_header Connection "upgrade";
      proxy_set_header X-Real-IP $remote_addr;
      proxy_set_header X-Forwarded-Proto $scheme;
      proxy_set_header X-Forwarded-Prefix /myapp;
      proxy_read_timeout 86400s;
  }
  location /myapp/ {
      proxy_pass http://127.0.0.1:4343/;           # trailing slash strips /myapp
      proxy_set_header X-Real-IP $remote_addr;
      proxy_set_header X-Forwarded-Proto $scheme;
      proxy_set_header X-Forwarded-Prefix /myapp;
  }
  ```

  `Http.forwarded_prefix` trusts `X-Forwarded-Prefix` only from a loopback
  peer, so bind the daemon to `127.0.0.1`. `Auth` uses it as the cookie
  `Path`; use `Url_path.join_prefix` if you report absolute paths to clients.
- **Client**: use only relative URLs (`Fetch.text "api/status"`,
  `App_base.ws_url "sync"`, `<script src="app.js">`, manifest
  `"start_url": "./", "scope": "./"`) and serve `index.html` at the mount
  directory with its trailing slash.
- **Service worker**: register with `Service_worker.register ()` (scope `./`);
  inside the worker resolve everything against `self.registration.scope`,
  and only delete your own caches on `activate` (Cache Storage, IndexedDB and
  localStorage are per-origin, shared by every app on the host: prefix cache
  names, IndexedDB names and localStorage keys with the app name).

## Using it from an app

```sh
git submodule add https://github.com/cyrus-/cycommon.git vendor/cycommon
echo '(vendored_dirs vendor)' > dune     # build cycommon as part of the workspace, quietly
```

then add e.g. `cycommon.node` / `cycommon.web` to a dune stanza's
`libraries`. Clone apps with `git clone --recurse-submodules` (or run
`git submodule update --init`).

## Developing

```sh
opam exec --switch=hazel-jsoo6 -- dune build
opam exec --switch=hazel-jsoo6 -- dune runtest
```

`dune runtest` runs the alcotest suite for `cycommon.pure` (`test/`) and a
small js_of_ocaml suite under `node` for the Node bindings (`test/node/`).

Requires OCaml >= 5.1, dune >= 3.16, js_of_ocaml (+ppx) 6.x, yojson,
alcotest (tests).

## License

MIT, see [LICENSE](LICENSE).
