// Bundle the browser Automerge vendor object (js/vendor_browser.mjs ->
// globalThis.AutomergeVendor) and copy the Automerge wasm next to it.
//
// This file imports only Node built-ins: the app passes in its own esbuild and
// the node_modules directory holding the @automerge/* packages, so cycommon can
// live in a git submodule without its own npm install.
//
//   import * as esbuild from "esbuild";
//   import { buildBrowserVendor } from "../vendor/cycommon/js/build_vendor.mjs";
//   await buildBrowserVendor({ esbuild, nodeModules: path.join(here, "node_modules"), outDir: webDir });

import * as fs from "node:fs";
import * as path from "node:path";
import { fileURLToPath } from "node:url";

const here = path.dirname(fileURLToPath(import.meta.url));

export async function buildBrowserVendor({
  esbuild,
  nodeModules,
  outDir,
  jsName = "automerge_vendor.js",
  wasmName = "automerge.wasm",
  minify = true,
}) {
  if (!esbuild || !nodeModules || !outDir) {
    throw new Error("buildBrowserVendor: esbuild, nodeModules and outDir are required");
  }
  await esbuild.build({
    entryPoints: [path.join(here, "vendor_browser.mjs")],
    bundle: true,
    format: "iife",
    minify,
    target: ["es2020"],
    nodePaths: [nodeModules],
    outfile: path.join(outDir, jsName),
    logLevel: "warning",
  });
  const wasmSrc = path.join(
    nodeModules,
    "@automerge/automerge/dist/mjs/wasm_bindgen_output/web/automerge_wasm_bg.wasm"
  );
  fs.copyFileSync(wasmSrc, path.join(outDir, wasmName));
  return { js: path.join(outDir, jsName), wasm: path.join(outDir, wasmName) };
}
