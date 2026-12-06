# Implementation Plan: ComfyColab macOS Native Desktop Application (v2)

**Branch**: `001-comfycolab-macos-v2` | **Date**: 2026-12-06 | **Spec**: [spec.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/spec.md)

**Input**: Feature specification from [spec.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/spec.md), Knowledge Graph [GRAPH_REPORT.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/graphify-out/GRAPH_REPORT.md), and Constitution [constitution.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/.specify/memory/constitution.md).

## Summary

Build a native macOS desktop control-plane application (`ComfyColab`) that provisions Google Colab GPU runtimes via `google-colab-cli`, mounts Google Drive (`MyDrive/ComfyUI_Data/`), opens a **single** OpenSSH `ProxyCommand` tunnel forwarding local port `8188`, and delegates all remote ComfyUI setup, optimization, custom-node `.tar.zst` backup, patching, and model downloading to the repository's existing `comfycolab` Python engine. The macOS app runs ComfyUI detached on the Colab VM so transient Wi-Fi drops or macOS Sleep never interrupt active renders, monitors VRAM/queue locally every `5s`, enforces Idle Auto-Stop + Quit/Sleep interception, launches an External-Browser MVP first, and upgrades to a full `WKUIDelegate` + `WKDownloadDelegate` embedded `WKWebView` plus integrated model downloader.

## Technical Context

**Language/Version**: Swift 5.9+ (macOS client) & Python `>=3.10` (existing `comfycolab` engine, tested locally on Python 3.13)

**Primary Dependencies**:
- macOS: SwiftUI, AppKit (`NSStatusItem`/`MenuBarExtra`, `NSWorkspace`, `NSApplicationDelegate`), WebKit (`WKWebView`, `WKUIDelegate`, `WKDownloadDelegate`), UserNotifications (`UNUserNotificationCenter`), Darwin POSIX (`forkpty`)
- Local CLI tools: `google-colab-cli` (`colab`), OpenSSH `/usr/bin/ssh`, `ssh-keygen`, `uv`
- Remote VM: existing `comfycolab` package (stdlib-only Python), `uv`, `aria2c`, `zstd`, `git`

**Storage**:
- Google Drive (`MyDrive/ComfyUI_Data/`): 37 model directories ([model_folders.json](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/config/model_folders.json)), flat `input/` & `output/`, `user/default/workflows/`, `backup/custom_nodes_backup.tar.zst`, `backup/custom_nodes_manifest.json`, `config/tokens.json`
- macOS local: `UserDefaults` (`AppSettings`), `~/.config/colab-cli/settings.json` & `sessions.json`, `~/.ssh/id_ed25519(.pub)`, OS Keychain (`google-colab-cli`)

**Testing**: `unittest` (`tests/test_comfycolab.py` — currently 24 passing tests) & SwiftPM `XCTest` (`ComfyColabCoreTests`)

**Target Platform**: macOS 14.0+ (Sonoma / Sequoia, Apple Silicon `arm64` & Intel `x86_64`) controlling Google Colab Linux x86_64 GPU VMs (`T4`, `L4`, `G4`, `A100`, `H100`)

**Project Type**: Hybrid Monorepo (Python headless engine + thin Bash launcher + macOS SwiftPM/Xcode desktop application)

**Performance Goals**:
- Warm VM boot with `.tar.zst` backup restore `< 90s`
- `5.0s` local HTTP telemetry poll cycle with `< 10ms` local latency and `0` additional SSH connections
- Local-port probing `< 100ms` across `8188...8199`

**Constraints**:
- Strictly 1 concurrent `colab ssh --proxy-mode` tunnel per runtime (HTTP `429` prevention)
- App Sandbox disabled (`com.apple.security.app-sandbox = false`) -> Direct DMG distribution, no Mac App Store
- Paid Colab tier required (`Colab Pro`, `Pro+`, or Pay-as-you-go Compute Units)
- Colab `drivemount` hard timeout `120s` (`timeout_ms=120000`)

**Scale/Scope**: Single-user desktop workstation orchestrating 1 active remote GPU session, 37 model categories, 21 default custom nodes (`17` core + `4` video)

## Constitution Check

*GATE: Must pass before Phase 0 research. Re-check after Phase 1 design.*

| Principle | Pre-Design Gate | Post-Design Verification |
| :--- | :--- | :--- |
| **I. Single Source of Truth (`MyDrive/ComfyUI_Data/`)** | PASS | Verified in `data-model.md` (`AppSettings.driveDataPath`), `contracts/python-headless-cli.md`, and `mount_google_drive()` pre-mount fix. Zero `ComfyUI_Cloud/` divergence. |
| **II. Thin Control Plane, Shared Python Engine** | PASS | Verified in `contracts/python-headless-cli.md`: `scripts/remote_bootstrap.sh` is ~25 lines calling `python3 -m comfycolab serve-headless`, reusing `launch_setup()`, `apply_all_patches()`, `create_compact_nodes_backup()`, `download_model_file()`. |
| **III. Single SSH Tunnel & Decoupled Survival** | PASS | Verified in `contracts/colab-cli-pty-ssh.md`: absolute `ProxyCommand` path, `-o ExitOnForwardFailure=yes`, detached `--detach` server (`/tmp/comfycolab_server.pid` + `tail -F /tmp/comfyui.log`), strict process teardown + 2s cooldown before reconnect. |
| **IV. Compute Units Safety & Policy Transparency** | PASS | Verified in `contracts/comfyui-http-telemetry.md` & `spec.md`: `/system_stats` + `/queue` polling, idle pause during `.reconnecting`, 2-minute pre-warning, Quit/Sleep interception, explicit Colab Pro/PAYG disclosure. |
| **V. Test-Driven Smallest Complete Change** | PASS | Verified: Python engine changes tested via `unittest` in `tests/test_comfycolab.py`; Swift core decoupled into `ComfyColabCore` SwiftPM target for deterministic `XCTest`; Task 0 empirical PoC gates PTY parser work. |

## Architecture & Graphify Integration

### Graphify Codebase Analysis (`graphify-out/GRAPH_REPORT.md`)
AST extraction mapped **314 nodes, 743 edges, 11 communities** (`commit b8757170`). Key integration touchpoints:
- **Community 5 & 4 (`comfycolab/__init__.py`, `comfycolab/tunnel.py`)**: Reuse `launch_setup()` (`19` edges) and `run_comfyui()` (`18` edges) by introducing `method="None"` (skipping Colab-Proxy/Cloudflare/Tailscale while preserving `kill_existing_processes()`, `validate_and_heal_symlinks()`, `ensure_pixaroma_latest()`, `enable_tcmalloc()`, `PYTORCH_CUDA_ALLOC_CONF`, and `build_comfyui_launch_args(..., local_only_bind=True)`).
- **Community 0 & 1 (`comfycolab/environment.py`, `comfycolab/cli.py`)**: Patch `mount_google_drive()` to recognize pre-mounted `/content/drive/MyDrive` inside SSH sessions, and add `serve-headless` + `download` to `cli.py` (`main()`, `15` edges).
- **Community 0 (`comfycolab/downloader.py`)**: Reuse `download_model_file()` (`13` edges), `process_batch_text()`, `load_or_save_tokens()`, and `redact_url_tokens()` directly via `comfycolab download`.

### System Topology

```text
+-------------------------------------------------------------------+
| macOS Native App (ComfyColab.app — Non-Sandboxed)                 |
|  SwiftUI Dashboard · MenuBarExtra · AuthPromptSheet · WKWebView   |
|  +-----------------------+    +--------------------------------+  |
|  | ComfyColabCore        |    | Telemetry & Safety             |  |
|  | - PreFlightService    |    | - TelemetryService (5s poll)   |  |
|  | - PTYProcessRunner    |    | - IdleWatchdog (pause on drop) |  |
|  | - PTYOutputParser     |    | - Quit/Sleep AppDelegate Guard |  |
|  | - ColabOrchestrator   |    +---------------+----------------+  |
|  +-----------+-----------+                    |                   |
+--------------|--------------------------------|-------------------+
               | PTY (`colab new`/`drivemount`) | HTTP 127.0.0.1:<localPort>
               | + 1 SSH (`ProxyCommand`)       |
               ▼                                ▼
+-------------------------------------------------------------------+
| Single OpenSSH Tunnel (`-L 127.0.0.1:<localPort>:127.0.0.1:8188`)  |
| ProxyCommand: `<ABS_COLAB> ssh --proxy-mode -s comfy-app`         |
+-------------------------------------------------------------------+
               | WebSocket SSH Bridge
               ▼
+-------------------------------------------------------------------+
| Google Colab Paid GPU VM                                          |
|  1. /content/drive/MyDrive/ComfyUI_Data (mounted by drivemount)   |
|  2. scripts/remote_bootstrap.sh -> comfycolab serve-headless      |
|  3. Detached ComfyUI PID (/tmp/comfycolab_server.pid) -> 127.0.0.1:8188 |
|  4. SSH keeps alive via `tail -n 100 -F /tmp/comfyui.log`         |
+-------------------------------------------------------------------+
```

## Project Structure

### Documentation (this feature)

```text
specs/001-comfycolab-macos-v2/
├── plan.md              # This file
├── research.md          # Phase 0 findings & decisions
├── data-model.md        # Entities, constraints & state transitions
├── quickstart.md        # PoC spike & E2E validation runbook
├── contracts/           # Python CLI, PTY/SSH, HTTP telemetry schemas
│   ├── python-headless-cli.md
│   ├── colab-cli-pty-ssh.md
│   └── comfyui-http-telemetry.md
└── tasks.md             # Dependency-ordered task list
```

### Source Code (repository root)

```text
ComfyColab/
├── v1-colab-notebook/               # Preserved v1 Colab Notebook + Tailscale source tree (untouched)
└── v2-macos-app/                    # v2 Headless Python Engine + macOS Native Liquid Glass App
    ├── comfycolab/
    │   ├── __init__.py              # Add launch_headless() reusing launch_setup() + run_comfyui(method="None")
    │   ├── environment.py           # Detect pre-mounted /content/drive/MyDrive in mount_google_drive()
    │   ├── tunnel.py                # Support method="None", stage markers, detached server spawn
    │   └── cli.py                   # Add `serve-headless` and `download` subcommands
    ├── scripts/
    │   └── remote_bootstrap.sh      # Thin launcher (repo sync + serve-headless --detach + tail log)
    ├── tests/
    │   └── test_comfycolab.py       # 24 existing tests + headless/pre-mount/CLI tests
    └── macos/
        └── ComfyColab/
            ├── Package.swift        # SwiftPM library (ComfyColabCore) + XCTest target (ComfyColabCoreTests) + App target
            ├── scripts/
            │   └── build_app.sh     # Zero-dependency Release .app bundle + Info.plist + codesign script
            ├── Sources/
            │   ├── ComfyColabCore/
            │   │   ├── Models/
            │   │   │   ├── AppState.swift
            │   │   │   ├── GPUConfig.swift
            │   │   │   ├── AppSettings.swift
            │   │   │   ├── TelemetryModels.swift
            │   │   │   └── AppStrings.swift     # VI primary / EN secondary UI localization
            │   │   └── Services/
            │   │       ├── PreFlightService.swift
            │   │       ├── PTYProcessRunner.swift
            │   │       ├── PTYOutputParser.swift
            │   │       ├── SSHCommandBuilder.swift
            │   │       ├── ColabOrchestrator.swift
            │   │       ├── TelemetryService.swift
            │   │       ├── IdleWatchdog.swift
            │   │       └── WebViewNavigationHelper.swift
            │   └── ComfyColabApp/
            │       ├── App/
            │       │   ├── ComfyColabApp.swift
            │       │   └── AppDelegate.swift
            │       ├── Theme/
            │       │   └── LiquidGlassTheme.swift   # Dark Mode Only + Native macOS 26+ Liquid Glass & 14-15 fallback
            │       ├── Views/
            │       │   ├── DashboardView.swift
            │       │   ├── AuthPromptSheet.swift
            │       │   ├── LogConsoleView.swift
            │       │   ├── MenuBarView.swift
            │       │   ├── SettingsView.swift
            │       │   ├── ComfyWebView.swift
            │       │   └── ModelDownloaderSheet.swift
            │       └── Resources/
            │           ├── Info.plist
            │           └── ComfyColab.entitlements
            └── Tests/
                └── ComfyColabCoreTests/
                    ├── ModelsAndStateTests.swift
                    ├── PreFlightServiceTests.swift
                    ├── PTYOutputParserTests.swift
                    ├── SSHCommandBuilderTests.swift
                    ├── ColabOrchestratorTests.swift
                    ├── TelemetryAndWatchdogTests.swift
                    └── WebViewPolicyTests.swift
```

**Structure Decision**: Dual-version monorepo separating untouched `v1-colab-notebook/` from active `v2-macos-app/`, with macOS business logic isolated in `ComfyColabCore` (`swift test`) and UI built strictly in Apple HIG Dark Mode + Liquid Glass (Vietnamese primary, English secondary).

## Phased Delivery Strategy

1. **Phase 0 — Empirical PoC Spike**: Install `google-colab-cli`, verify paid Colab entitlement, capture verbatim `oauth2` & `drivemount` TTY prompts, and benchmark ComfyUI WebSocket over `ssh -L 8188`.
2. **Phase 1 — Python Headless Engine**: Extend `comfycolab` (`environment.py`, `tunnel.py`, `__init__.py`, `cli.py`) + `scripts/remote_bootstrap.sh` with full `unittest` coverage.
3. **Phase 2 — Swift Core & Orchestration**: Build `ComfyColabCore` models, `PreFlightService`, `PTYProcessRunner`, `PTYOutputParser`, `SSHCommandBuilder`, `ColabOrchestrator`, `TelemetryService`, and `IdleWatchdog` via TDD.
4. **Phase 3 — Native MVP App (US1 + US2)**: Deliver `DashboardView`, `AuthPromptSheet`, `LogConsoleView`, `MenuBarView`, `SettingsView`, `AppDelegate` Quit/Sleep guard, opening ComfyUI in default browser (`ExternalBrowser` mode).
5. **Phase 4 — Embedded WKWebView (US3)**: Add `ComfyWebView` with complete `WKUIDelegate` (OpenPanel + JS dialogs), `WKDownloadDelegate` (`blob:` + collision-safe save), drag-drop, edit shortcuts, and external browser fallback.
6. **Phase 5 — Integrated Model Downloader & Release Packaging (US4)**: Add `ModelDownloaderSheet` + `xcodebuild` release packaging and DMG/notarization workflow.

## Complexity Tracking

No Constitution violations requiring exceptions. External Browser MVP before Embedded `WKWebView` and SwiftPM `ComfyColabCore` separation reduce risk without introducing multi-project bloat.
