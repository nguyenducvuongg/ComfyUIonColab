# Data Model & State Machine: ComfyColab macOS Native (v2)

**Spec**: [spec.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/spec.md) | **Plan**: [plan.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/plan.md)

---

## 1. Entities & Field Constraints

### 1.1 `GPUConfig`
Represents the Colab VM hardware allocation parameters.

| Field | Type | Constraints / Values |
| :--- | :--- | :--- |
| `gpuType` | `GPUType` (`String`, `Codable`, `CaseIterable`) | One of `"T4"`, `"L4"`, `"G4"`, `"A100"`, `"H100"`; default `"T4"` |
| `highMem` | `Bool` | Default `false`; maps to `--high-mem` on `colab new` |

### 1.2 `AppSettings`
Persisted user preferences (`UserDefaults` JSON-encoded or per-key under `com.comfycolab.app`).

| Field | Type | Constraints / Default |
| :--- | :--- | :--- |
| `sessionName` | `String` | Non-empty, regex `^[a-z0-9][a-z0-9-]{1,31}$`; default `"comfy-app"` |
| `driveDataPath` | `String` | Absolute Colab path; default `"/content/drive/MyDrive/ComfyUI_Data"` |
| `preferredLocalPort` | `Int` | Range `1024...65535`; default `8188` (probe `preferredLocalPort...(preferredLocalPort + 11)`) |
| `idleStopMinutes` | `Int` | Range `5...240` (or `0` to disable); default `20` |
| `updateNodes` | `Bool` | Default `true` |
| `installVideoNodes` | `Bool` | Default `true` |
| `useDriveBackup` | `Bool` | Default `true` |
| `enableOutputToInputSync` | `Bool` | Default `true` |
| `openMode` | `OpenMode` (`String`, `Codable`) | `externalBrowser` (MVP default) \| `embeddedWebView` |
| `language` | `AppLanguage` (`String`, `Codable`, `CaseIterable`) | `vi` (default, Tiếng Việt chính) \| `en` (English phụ) |

### 1.3 `AppState`
Canonical session lifecycle state machine (`Equatable`, `Sendable`).

| Case | Associated Values | Meaning |
| :--- | :--- | :--- |
| `idle` | — | No active session managed by app |
| `preFlight` | — | Checking/provisioning `colab` binary, `id_ed25519`, `settings.json` |
| `waitingForColabAuth` | `authURL: URL?` | First-run `colab` CLI `oauth2` prompt (`token_usage=remote`); awaiting pasted code |
| `provisioning` | `gpu: GPUConfig` | Running `colab new -s <sessionName> --gpu <gpuType> [--high-mem]` |
| `waitingForDriveAuth` | `authURL: URL?`, `promptKind: DrivePromptKind`, `deadline: Date` | Running `colab drivemount -s <sessionName>`; `deadline` = `start + 120s` |
| `bootstrapping` | `stage: BootstrapStage`, `progress: Double` (`0.0...1.0`) | Single SSH tunnel open; executing `scripts/remote_bootstrap.sh` & `comfycolab serve-headless` |
| `ready` | `localURL: URL` | `GET http://127.0.0.1:<localPort>/system_stats` returned HTTP `200` |
| `reconnecting` | `attempt: Int` (`>= 1`), `maxAttempts: Int` (`default 5`) | SSH tunnel dropped unexpectedly; awaiting clean teardown & re-establish without killing VM ComfyUI |
| `stopping` | — | Closing SSH tunnel, halting telemetry, running `colab stop -s <sessionName>` |
| `error` | `AppError` | Recoverable failure with Retry / Force Stop actions |

### 1.4 `DrivePromptKind`
Distinguishes how `colab drivemount` expects confirmation on the PTY.

| Case | Meaning |
| :--- | :--- |
| `pressEnter` | CLI printed authorization URL (and already opened browser); awaits `\n` |
| `pasteCode` | Fallback prompt asking for pasted authorization code + `\n` |

### 1.5 `BootstrapStage`
Ordered setup phases emitted by `comfycolab serve-headless` / `scripts/remote_bootstrap.sh` via `[COMFYCOLAB_STAGE:<RAW>]`.

| Case (`rawValue`) | Progress (`Double`) | Mapping in `comfycolab` |
| :--- | :--- | :--- |
| `REPO_SYNC` | `0.10` | `scripts/remote_bootstrap.sh` git clone/pull `/content/ComfyUIonColab` |
| `DRIVE_CHECK` | `0.20` | `mount_google_drive()` verifies `/content/drive/MyDrive` |
| `COMFY_CORE` | `0.35` | `clone_or_update_comfyui()`, `install_system_dependencies()`, `install_comfyui_requirements()` |
| `SYMLINKS` | `0.50` | `setup_model_symlinks()`, `setup_io_directories()`, `setup_user_and_workflows()`, `start_output_to_input_sync_daemon()` |
| `PATCHES` | `0.60` | `apply_all_patches()` |
| `CUSTOM_NODES` | `0.75` | `restore_custom_nodes_backup()`, `setup_all_custom_nodes()`, `create_compact_nodes_backup()`, `install_custom_nodes_requirements()` |
| `LAUNCHING` | `0.90` | `verify_pytorch_cuda()`, `ensure_transformers_compatibility()`, `enable_tcmalloc()`, detached `main.py` spawn |
| `READY` | `1.00` | `http://127.0.0.1:8188/system_stats` responds HTTP `200` |

### 1.6 `AppError`
Typed failure classifier (`Error`, `Equatable`, `LocalizedError`).

| Case | Fields | Trigger Condition |
| :--- | :--- | :--- |
| `cliMissing` | — | `colab` binary not found in `/opt/homebrew/bin`, `~/.local/bin`, `/usr/local/bin`, or `PATH` |
| `sshKeyGenerationFailed` | `detail: String` | `ssh-keygen -t ed25519` failed or `~/.ssh/id_ed25519.pub` unreadable |
| `colabAuthFailed` | `detail: String` | Invalid/expired OAuth code or CLI auth exit != `0` |
| `driveMountTimeout` | — | Exceeded `120s` Colab `drivemount` deadline or `ValueError: mount failed` |
| `gpuUnavailable` | `gpu: GPUType`, `detail: String` | HTTP `429`/`503` capacity error or runtime assignment denied for requested GPU |
| `freeTierRestricted` | `detail: String` | Account entitlement error on `colab ssh` / paid GPU tier |
| `sshConcurrencyLimit429` | — | `[colab] Already-active SSH session (HTTP 429)` |
| `localPortBusy` | `range: ClosedRange<Int>` | No free TCP port in `preferredLocalPort...(preferredLocalPort + 11)` |
| `bootstrapFailed` | `detail: String` | Remote bootstrap or `comfycolab serve-headless` exited non-zero |
| `unknown` | `detail: String` | Unclassified non-zero exit or OS error |

### 1.7 `TelemetrySnapshot`
Immutable snapshot produced every `5s` while `AppState == .ready`.

| Field | Type | Validation / Source |
| :--- | :--- | :--- |
| `gpuName` | `String` | `devices[0].name` from `/system_stats` (fallback `"Colab GPU"`) |
| `vramUsedBytes` | `Int64` | `max(0, vram_total - vram_free)` |
| `vramTotalBytes` | `Int64` | `devices[0].vram_total >= 0` |
| `ramUsedBytes` | `Int64` | `max(0, ram_total - ram_free)` from `system` |
| `ramTotalBytes` | `Int64` | `system.ram_total >= 0` |
| `queueRunningCount` | `Int` | `queue_running.count >= 0` from `/queue` |
| `queuePendingCount` | `Int` | `queue_pending.count >= 0` from `/queue` |
| `idleSeconds` | `TimeInterval` | `>= 0`; resets to `0` when `queueRunningCount + queuePendingCount > 0` |
| `fetchedAt` | `Date` | Local timestamp of poll completion |

### 1.8 `ColabSessionRecord`
Discovered remote runtime for Re-attach (`Equatable`, `Identifiable`).

| Field | Type | Validation / Source |
| :--- | :--- | :--- |
| `id` (`name`) | `String` | Session name (e.g., `"comfy-app"`) |
| `gpu` | `String?` | Accelerator string if reported |
| `status` | `String` | Active/running status string |
| `source` | `DiscoverySource` (`cli` \| `sessionsJson`) | Origin of discovery |

### 1.9 `ModelDownloadRequest`
Input payload for US4 integrated downloader.

| Field | Type | Validation |
| :--- | :--- | :--- |
| `mode` | `DownloadMode` (`single` \| `batch`) | Required |
| `url` | `String` | Valid `http://` or `https://` URL when `mode == .single` |
| `folder` | `String` | Non-empty; normalized via `comfycolab.downloader.normalize_folder_name` |
| `customFilename` | `String?` | Optional filename override (single-segment basename only, no `/`) |
| `batchText` | `String` | Multiline `[folder]\nURL | filename` text when `mode == .batch` |
| `civitaiApiKey` | `String?` | Optional; passed securely (never logged in plaintext) |
| `hfToken` | `String?` | Optional; passed securely (never logged in plaintext) |
| `skipExisting` | `Bool` | Default `true` |

---

## 2. State Machine Transitions

```text
idle ──(startSession)──► preFlight
  ▲                        ├──(missing CLI/key, user cancels)──► idle
  │                        ├──(CLI auth required)──► waitingForColabAuth ──(code ok)──► provisioning
  │                        ├──(existing active session -> Re-attach)──► bootstrapping
  │                        └──(env ok)──► provisioning
  │                                            ├──(capacity/tier error)──► error(gpuUnavailable|freeTierRestricted)
  │                                            └──(VM created)──► waitingForDriveAuth
  │                                                                   ├──(timeout 120s)──► error(driveMountTimeout)
  │                                                                   └──(mounted)──► bootstrapping
  │                                                                                     ├──(HTTP 200 /system_stats)──► ready
  │                                                                                     └──(fail)──► error(bootstrapFailed)
  │
  ├──(stop complete)◄── stopping ◄──(user Stop / Idle Auto-Stop / Quit Confirm)── ready ◄──(success)── reconnecting
  │                                                                                 │                     ▲
  └──────────────────────────(Force Stop / Reset)── error ◄──(maxAttempts exceeded)─┴──(3 poll fails)─────┘
```
