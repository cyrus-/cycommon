// Browser vendor entry: exposes Automerge (slim + lazily initialised wasm),
// automerge-repo, the IndexedDB storage adapter and the WebSocket client
// adapter on globalThis.AutomergeVendor (read by Cycommon_automerge).

import { initializeWasm, next as Automerge } from "@automerge/automerge/slim";
import { Repo } from "@automerge/automerge-repo/slim";
import { IndexedDBStorageAdapter } from "@automerge/automerge-repo-storage-indexeddb";
import { BrowserWebSocketClientAdapter } from "@automerge/automerge-repo-network-websocket";

let wasmReady = null;
function initWasm(wasmUrl = "automerge.wasm") {
  if (!wasmReady) wasmReady = initializeWasm(fetch(wasmUrl));
  return wasmReady;
}

globalThis.AutomergeVendor = {
  initWasm,
  Automerge,
  Repo,
  IndexedDBStorageAdapter,
  BrowserWebSocketClientAdapter,
};
