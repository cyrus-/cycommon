(** Thin bindings to Node built-ins and npm modules.

    A Node launcher (ESM) must set, before loading the js_of_ocaml bundle:
    {[
      globalThis.CycommonNodeDeps = {
        repoRoot, fs, path, http, os, crypto, execFile,      // node built-ins
        chokidar,                                            // for watch_dir
        NodeFSStorageAdapter, NodeWSServerAdapter,           // automerge-repo adapters
        WebSocketServer,                                     // from "ws"
      };
      globalThis.AutomergeVendor = { Automerge, Repo };     // see Cycommon_automerge
    ]}
    Only the fields a program actually uses need to be present. *)

open Js_of_ocaml

val deps_global : string ref
(** Name of the global holding the npm/built-in modules (default ["CycommonNodeDeps"]). *)

val deps : unit -> Js.Unsafe.any
val fs_mod : unit -> Js.Unsafe.any
val path_mod : unit -> Js.Unsafe.any
val http_mod : unit -> Js.Unsafe.any
val os_mod : unit -> Js.Unsafe.any
val crypto_mod : unit -> Js.Unsafe.any
val chokidar_mod : unit -> Js.Unsafe.any

(** {2 Crypto} *)

val sha256_hex : string -> string
val hmac_sha256_hex : key:string -> msg:string -> string

val timing_safe_equal_hex : string -> string -> bool
(** Constant-time equality; [false] if lengths differ or are 0. *)

val random_hex : int -> string
(** [random_hex n]: [n] cryptographically random bytes ([crypto.randomBytes]),
    hex-encoded (so [2n] characters). For session ids, OAuth state, tokens. *)

(** {2 Process & environment} *)

val process_obj : unit -> Js.Unsafe.any

val env_opt : string -> string option
(** Unset and empty both give [None]. *)

val env_default : string -> string -> string
val env_int : string -> int -> int
val on_process_signal : string -> (unit -> unit) -> unit
val process_exit : int -> unit

val repo_root : unit -> string
(** [deps().repoRoot]. *)

val homedir : unit -> string

(** {2 Paths & files (synchronous)} *)

val path_join : string list -> string
val path_dirname : string -> string
val path_relative : from:string -> to_:string -> string
val path_resolve : string list -> string
val exists_sync : string -> bool
val file_mtime_ms : string -> float
(** 0. if missing. *)

val mkdir_p : string -> unit
val read_file_utf8 : string -> string option
val read_file_buffer : string -> Js.Unsafe.any option
val write_file_atomic_utf8 : ?mode:int -> string -> string -> unit
(** Write to [p ^ ".tmp"], then rename; creates parent directories. With
    [mode] (e.g. [0o600] for files holding secrets) the file gets exactly that
    permission before it is renamed into place. *)

val chmod : string -> int -> unit

val write_file_atomic_bytes : string -> Js.Unsafe.any -> unit
val unlink_if_exists : string -> unit
val is_directory : string -> bool
val readdir_names : string -> string list

val list_files_recursive : string -> string list
(** All files under a directory, skipping dot-files and dot-directories. *)

(** {2 Time & logging} *)

val now_ms : unit -> float
val format_timestamp_hm : unit -> string
(** Local time as ["YYYY-MM-DD HH:MM"]. *)

val set_timeout : int -> (unit -> unit) -> Js.Unsafe.any
val clear_timeout : Js.Unsafe.any -> unit
val set_interval : int -> (unit -> unit) -> Js.Unsafe.any
val clear_interval : Js.Unsafe.any -> unit

val log_tag : string ref
(** If non-empty, log lines are prefixed with ["[tag] "]. *)

val log_info : string -> unit
val log_err : string -> unit

(** {2 Subprocesses, watching, Automerge Node adapters} *)

val exec_file : cwd:string -> string -> string list -> ((string, string) result -> unit) -> unit
(** Async [child_process.execFile] with a 30 s timeout. [Ok stdout] or
    [Error stderr_or_message]. *)

val watch_dir : string -> on_change:(string -> unit) -> Js.Unsafe.any
(** chokidar watcher on [add]/[change] (not initial files), with write-finish
    stabilisation. *)

val create_nodefs_storage : string -> Js.Unsafe.any
val create_wss : unit -> Js.Unsafe.any
(** [new WebSocketServer({ noServer: true })]. *)

val create_ws_server_adapter : Js.Unsafe.any -> Js.Unsafe.any
val wss_client_count : Js.Unsafe.any -> int
