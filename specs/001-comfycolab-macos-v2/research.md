# Research & Architecture Decisions: ComfyColab macOS Native (v2)

**Date**: 2026-12-06 | **Spec**: [spec.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/spec.md) | **Codebase Graph**: [GRAPH_REPORT.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/graphify-out/GRAPH_REPORT.md)

## 1. Existing Codebase & Knowledge Graph Findings

AST extraction via `graphify extract . --code-only` (`commit b8757170`) indexed **314 nodes, 743 edges, 11 communities** with zero import cycles. The top architectural hubs govern five clear subsystems:

1. **Setup Orchestration (`comfycolab/__init__.py`)**: `launch_setup()` (19 edges) coordinates Drive mounting, `ComfyUI` clone/update, `uv` + APT system tool installation, 37-folder model symlinks (`config/model_folders.json`), flat I/O directories, core monkey patches, `.tar.zst` custom-node restore/backup, `Output -> Input` live sync, `Smart Live Backup` daemon, and PyTorch CUDA / Transformers verification.
2. **Runtime & Tunneling (`comfycolab/tunnel.py`, `comfycolab/ssh_tunnel.py`)**: `run_comfyui()` (18 edges) and `start_tailscale_ssh_tunnel()` (20 edges) manage process lifecycle, TCMalloc `LD_PRELOAD`, `PYTORCH_CUDA_ALLOC_CONF="expandable_segments:True"`, symlink healing, and ComfyUI execution.
3. **Custom Nodes & Pixaroma (`comfycolab/custom_nodes.py`, `comfycolab/patches.py`)**: `create_compact_nodes_backup()` (18 edges), `ensure_pixaroma_latest()` (17 edges), `install_custom_nodes_requirements()` (13 edges), `setup_all_custom_nodes()` (11 edges).
4. **CUDA & Environment (`comfycolab/environment.py`, `comfycolab/cli.py`)**: `get_pytorch_cuda_index_url()` (14 edges), `main()` (15 edges).
5. **Model Downloader (`comfycolab/downloader.py`)**: `download_model_file()` (13 edges) handles multi-threaded `aria2c`, Civitai/HF token resolution, and log redaction.

**Critical Incompatibility Found in Existing Code:**
In `comfycolab/environment.py:L120-L148`, `mount_google_drive()` unconditionally tries `from google.colab import drive; drive.mount("/content/drive")` when `connect_drive=True`. Inside an SSH session provisioned by `colab drivemount`, there is no IPython kernel; `google.colab.drive` raises an exception and silently falls back to `DEFAULT_LOCAL_DATA_DIR` (`/content/ComfyUI_Data_Local`), losing persistent Drive storage.

---

## 2. Decision Log

### Decision 1: Unify Storage on `MyDrive/ComfyUI_Data/` and Reuse `comfycolab` Engine
- **Decision**: Keep `/content/drive/MyDrive/ComfyUI_Data` and all 37 symlinks (`comfycolab.storage`) as the single source of truth. Extend `comfycolab` with pre-mounted Drive detection (`mount_google_drive`), headless runner (`method="None"` / `launch_headless`), and CLI commands (`serve-headless`, `download`) invoked by a ~25-line `scripts/remote_bootstrap.sh`.
- **Rationale**: Eliminates v1's duplicate `MyDrive/ComfyUI_Cloud/` tree, preserves `.tar.zst` Smart Live Backup, `PROTECTED_PACKAGES` filtering, TCMalloc, `folder_paths.py`/`user_manager.py`/`VHS_LoadVideo` patches, and Pixaroma SHA256 workflow sync. Also fixes custom nodes (SEEDVR2, InsightFace, Rembg/BiRefNet) that ignore `extra_model_paths.yaml` and hardcode `ComfyUI/models/<dir>`.
- **Alternatives considered**:
  - *Standalone `bootstrap.sh` + `extra_model_paths.yaml` (v1 proposal)*: Rejected because it forks user Drive data and reimplements/drops battle-tested Python optimization logic.

### Decision 2: Support Dual Interactive Auth Flows (`google-colab-cli` OAuth2 vs `drivemount`)
- **Decision**: Model two distinct interactive states in `AppState`: `waitingForColabAuth(authURL:)` (first-time CLI `InstalledAppFlow` using `token_usage=remote` → copy-paste code saved to macOS Keychain under service `google-colab-cli`) and `waitingForDriveAuth(authURL:promptKind:deadline:)` (for `colab drivemount`, where the CLI already calls `utils.open_url_in_browser` and waits at a TTY prompt—typically `Enter`, or fallback code—with a `120s` Colab timeout).
- **Rationale**: v1 assumed only `colab drivemount` prompts for a pasted code and called `NSWorkspace.shared.open(url)` unconditionally, which causes a first-run hang before `drivemount` is even reached and opens duplicate browser tabs during `drivemount`.
- **Alternatives considered**:
  - *Single `waitingForDriveAuth` state (v1 proposal)*: Rejected; fails for any user whose macOS Keychain lacks a `google-colab-cli` OAuth token.

### Decision 3: Single `ProxyCommand` SSH Tunnel + Detached VM ComfyUI Process
- **Decision**: Maintain strictly one `ssh` process using `-o "ProxyCommand=<ABSOLUTE_COLAB_PATH> ssh --proxy-mode -s comfy-app"` and `-o ExitOnForwardFailure=yes`, dynamically selecting a free local port (`8188..8199`). On the Colab VM, `scripts/remote_bootstrap.sh` launches `python3 -m comfycolab serve-headless` detached (`setsid`/`nohup`, PID at `/tmp/comfycolab_server.pid`, logs at `/tmp/comfyui.log`), and the single SSH command streams `tail -n 200 -F /tmp/comfyui.log` while forwarding `-L 127.0.0.1:<localPort>:127.0.0.1:8188`.
- **Rationale**:
  1. Colab rejects concurrent `colab ssh` connections with `HTTP 429` (`Already-active SSH session`).
  2. macOS GUI `.app` bundles do not inherit `~/.zshrc` `PATH`; bare `ProxyCommand=colab ...` fails unless expanded to an absolute path.
  3. Detaching ComfyUI prevents Wi-Fi drops or macOS Sleep (`SIGHUP`) from killing active renders and makes Re-attach work genuinely.
  4. Teardown during reconnect must await full exit of both `ssh` and its child `colab ssh` proxy before spawning a replacement.
- **Alternatives considered**:
  - *Running `python main.py` foreground inside `ssh -t` (v1 proposal)*: Rejected; SSH drop kills ComfyUI mid-render.
  - *Tailscale overlay (`ssh_tunnel.py`)*: Kept in `comfycolab` for notebook users, bypassed on macOS desktop where `colab ssh --proxy-mode` removes the need for a Tailscale authkey and separate client daemon.

### Decision 4: Two-Phase UI Rollout (External Browser MVP → Complete `WKWebView`)
- **Decision**: Ship Phase 1 (MVP) opening `http://127.0.0.1:<localPort>` in the user's default browser (`NSWorkspace.shared.open`) alongside native Dashboard, Menu Bar telemetry, Idle Auto-Stop, and Quit/Sleep guards. Add embedded `WKWebView` in Phase 5 with **complete** `WKUIDelegate` (`runOpenPanelWith`, `runJavaScriptAlertPanelWithMessage`, `runJavaScriptConfirmPanelWithMessage`, `runJavaScriptTextInputPanelWithPrompt`), `WKNavigationDelegate.shouldPerformDownload`, `WKDownloadDelegate` (including `blob:` downloads), standard macOS Edit menu responders, and an always-visible "Open in External Browser" fallback button.
- **Rationale**: `WKWebView` without `WKUIDelegate` silently breaks ComfyUI `LoadImage` uploads and workflow save/rename prompts; isolating it to Phase 5 unblocks a reliable MVP early while delivering full native parity later.
- **Alternatives considered**:
  - *Embedded `WKWebView` as only interface in v1*: Rejected; exposes MVP to WebKit file-dialog/canvas regressions.

### Decision 5: Local HTTP Telemetry + Idle Watchdog Aware of Reconnects
- **Decision**: Poll `http://127.0.0.1:<localPort>/system_stats` and `/queue` every `5s` via `URLSession` (zero extra SSH processes). Pause idle accumulation during `reconnecting`, reset `idleSeconds = 0` whenever `queueRunningCount + queuePendingCount > 0`, send a `UNUserNotificationCenter` warning 2 minutes before limit, and invoke `colab stop -s comfy-app` at threshold (`idleStopMinutes`, default `20`).
- **Rationale**: Prevents false Auto-Stop triggers during temporary Wi-Fi drops while protecting Compute Units reliably.

### Decision 6: SwiftPM `ComfyColabCore` Test Target + Non-Sandboxed Direct Distribution
- **Decision**: Structure macOS code as a SwiftPM library (`ComfyColabCore`) covered by `XCTest` + thin SwiftUI/AppKit app layer (`ComfyColabApp`) packaged via `project.yml` / Xcode with `com.apple.security.app-sandbox = false`. Target direct DMG distribution (Developer ID + Notarization for public releases) and explicitly document the Colab Pro / Pro+ / Pay-as-you-go requirement.
- **Rationale**: Enables fast, deterministic `swift test` execution in CI and local terminal without needing an Xcode UI harness for core logic, while respecting macOS Sandbox constraints (external `colab`/`ssh`/`uv` binaries + `~/.ssh`).
- **Alternatives considered**:
  - *App Sandbox enabled with Security-Scoped Bookmarks*: Rejected; cannot reliably spawn `uv`-installed `colab` + OpenSSH `ProxyCommand` + `~/.ssh/id_ed25519` or access macOS Keychain for `google-colab-cli`.

### Decision 7: Pre-Implementation Empirical PoC Spike (Task 0)
- **Decision**: Verify `google-colab-cli` (`uv tool install google-colab-cli`) against a real paid Colab account before locking Swift PTY regex patterns, recording verbatim `stdout`/`stderr` of `colab new`, first-time OAuth, `colab drivemount`, `colab sessions`, `colab status`, and `colab stop`.
- **Rationale**: CLI prompt strings and `colab sessions` output formatting may shift across `google-colab-cli` minor releases; this machine currently has `uv`, `swift`, `xcodebuild`, `ssh`, `tailscale`, but neither `colab` nor `~/.ssh/id_ed25519`.

---

## 3. Task 0 Empirical PoC Findings (`google-colab-cli==0.8.1` & Xcode 27.2 SDK)

**Local setup verified on 2026-12-06 (`arm64` macOS `27.3`, Swift `6.4.2`, Xcode `27.2`, SDK `27.2`):**
- Installed `google-colab-cli==0.8.1` at `/Users/nguyenducvuong/.local/bin/colab`.
- Created `~/.ssh/id_ed25519` + `.pub` (`~/.ssh` mode `0700`) and `~/.config/colab-cli/settings.json` (`{"enable_update_check": false}`).
- Live `colab sessions < /dev/null` confirmed no stored Keychain OAuth token yet (user must interactively approve Google OAuth in browser on first launch).

### Exact Verbatim Strings Observed in `google-colab-cli==0.8.1` (`colab_cli/` package)
1. **First-run Colab OAuth2 (`auth.py:279-282` + live `colab sessions` output):**
   - `To authorize colab-cli, visit this URL in any browser:` -> indented `https://accounts.google.com/o/oauth2/auth?...&token_usage=remote...` -> `After approving, Google will display an authorization code.` -> `Enter the authorization code: `
   - **Important:** `colab` does **NOT** launch a browser during `_run_remote_flow`; the macOS app SHOULD open this URL once automatically.
2. **`colab drivemount` (`commands/automation.py:111-195`):**
   - `[colab] Intercepted Drive Auth Request. Connecting to ...`
   - `[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\n\n<uri>\n`
   - Calls `open_url_in_browser(uri)` automatically; if successful, emits `[colab] Opened the authorization page in your default browser.`
   - Reads `/dev/tty` with prompt: `Press Enter after you have granted access... `
   - On success emits `[colab] Credentials propagated. Resuming mount...`; on account mismatch emits `[colab] Drive credentials could not be propagated`.
3. **SSH & Reconnect (`commands/ssh.py:294-358, 840-894`):**
   - Accepts `id_ed25519.pub` or `id_ecdsa.pub` ONLY (rejects RSA).
   - Supports `--force` (`Kill all existing SSH sessions on the runtime before connecting. Use when a dead client causes HTTP 429 on reconnect.`) — hugely beneficial for reliable recovery!
   - Exact 429 strings: `SSH session limit reached (HTTP 429):` and `Already-active SSH session (HTTP 429):`.
   - Exact allocation failure strings (`commands/session.py:132-173`): `Allocation refused (precondition failed)`, `Backend rejected accelerator`, `Backend returned HTTP 502/503/504`, `[colab] Session READY.`
4. **`colab sessions` & `~/.config/colab-cli/sessions.json` (`state.py:25-38`, `session.py:73-96`):**
   - CLI line format: `[<name>] <endpoint> | Hardware: <X> | Shape: <Y> | Variant: <Z>[ | Status: <W>]`.
   - Empty state: `[colab] No active sessions found on server.`
   - `sessions.json` is a JSON dictionary keyed by session `name` with `token`, `url`, `endpoint`, `variant`, `accelerator`, `machine_shape`.

### Apple SDK 27.2 Liquid Glass & Bundling Findings
- **`xcodegen` is not installed** -> use SwiftPM (`swift build -c release`) + `scripts/build_app.sh` to assemble `build/ComfyColab.app` signed with `ComfyColab.entitlements`.
- **Native Liquid Glass APIs verified in `SwiftUICore.swiftinterface` & `SwiftUI.swiftinterface`:**
  - `@available(macOS 26.0, *) View.glassEffect(_ glass: Glass = .regular, in shape: some Shape = DefaultGlassEffectShape())`
  - `@available(macOS 26.0, *) Glass` (`.regular`, `.clear`, `.identity`, `.tint(_:)`, `.interactive(_:)`)
  - `@available(macOS 26.0, *) GlassEffectContainer(spacing:content:)`
  - `@available(macOS 26.0, *) .buttonStyle(.glass)` (and `.buttonStyle(.glass(_:))` on `@available(macOS 26.1, *)`).
  - Fallback for macOS `14.0...15.x`: dark smoked `.ultraThinMaterial` + specular hairline border.
