<!--
Sync Impact Report:
- Version change: template -> 1.0.0 (initial ratification)
- Modified principles: initial 5 core principles ratified for ComfyColab monorepo + macOS v2
- Added sections: Platform & Policy Constraints; Development Workflow & Quality Gates
- Removed sections: none
- Follow-up TODOs: none
-->
# ComfyColab Constitution

## Core Principles

### I. Single Source of Truth on Google Drive (`MyDrive/ComfyUI_Data/`)
All persistent user assets (37 normalized model categories in `config/model_folders.json`, flat `input/` and `output/`, `user/default/workflows/`, `backup/custom_nodes_backup.tar.zst` + `custom_nodes_manifest.json`, and `config/tokens.json`) MUST reside under `MyDrive/ComfyUI_Data/`. The macOS desktop app MUST NOT fork storage into a separate Drive folder (such as `ComfyUI_Cloud/`) or fall back to partial `extra_model_paths.yaml` mappings when full symlink mapping via `comfycolab.storage` is available.

### II. Thin Native Control Plane, Shared Python Engine
The macOS native app (`ComfyColab`) acts strictly as a local control plane and user interface responsible for pre-flight checks, PTY OAuth/drivemount orchestration, single SSH tunnel supervision, local HTTP telemetry, Idle Auto-Stop, and Quit/Sleep interception. Remote VM provisioning, CUDA/TCMalloc optimization, symlink healing, core patches (`user_manager.py`, `folder_paths.py`, `nodes.py`, `VHS_LoadVideo`), custom-node `.tar.zst` backup/restore, and model downloading MUST invoke the existing `comfycolab` Python package (`serve-headless`, `download`, `doctor`) through a thin bootstrap wrapper (`scripts/remote_bootstrap.sh`) rather than reimplementing setup logic in shell scripts.

### III. Single SSH Tunnel & Decoupled Server Survival
The desktop client MUST maintain at most one active `colab ssh --proxy-mode` tunnel per Colab runtime to avoid HTTP `429` concurrency errors, MUST invoke `colab` via its resolved absolute binary path in OpenSSH `ProxyCommand` (because macOS GUI apps do not inherit interactive shell `PATH`), and MUST include `-o ExitOnForwardFailure=yes`. On the Colab VM, the ComfyUI server process MUST run detached (`setsid`/`nohup` or `tmux`) independently of the SSH PTY lifecycle so transient Wi-Fi drops or macOS Sleep never send `SIGHUP` to abort active renders, enabling true Re-attach upon reconnect or app relaunch.

### IV. Compute Units Safety & Policy Transparency
GPU, VRAM, RAM, and execution queue telemetry MUST be polled solely via local forwarded HTTP endpoints (`http://127.0.0.1:<local_port>/system_stats` and `/queue`) without opening secondary SSH connections. The app MUST enforce Idle Auto-Stop with advance macOS notifications, live Menu Bar status with emergency Stop GPU, and Quit/Sleep guards while a session is active. Documentation, onboarding, and error handling MUST transparently state that `colab ssh` and GPU runtimes require a paid Colab tier (Colab Pro, Pro+, or Pay-as-you-go Compute Units); Free-tier WebUI tunneling is unsupported due to Google Colab Terms of Service and CLI capability limits.

### V. Test-Driven Smallest Complete Change
Every new Python CLI/engine capability and Swift `ComfyColabCore` state machine, PTY parser, SSH command builder, pre-flight checker, and idle watchdog MUST follow test-driven development (write failing test first, verify failure, implement minimal complete change, verify pass). All 24 existing Python tests in `tests/test_comfycolab.py` MUST remain passing. No speculative wrappers or premature abstractions may be added; empirical verification (local `google-colab-cli` PoC spike before Swift implementation, and non-sandboxed DMG/Xcode release checks) MUST be explicitly preserved before claiming completion.

## Platform & Policy Constraints

- **macOS Client Target**: macOS 14.0+ (Sonoma / Sequoia), Apple Silicon (`arm64`) & Intel (`x86_64`), Swift 5.9+, SwiftUI + AppKit (`NSStatusItem`/`MenuBarExtra`, `NSWorkspace`, `UNUserNotificationCenter`, and `WKWebView` with complete `WKUIDelegate` + `WKDownloadDelegate`).
- **Sandbox & Distribution Boundary**: App Sandbox MUST remain disabled (`com.apple.security.app-sandbox = false`) so the client can spawn external `colab`/`ssh`/`ssh-keygen`/`uv` binaries and access `~/.ssh` and `~/.config/colab-cli`. Consequently, distribution targets direct GitHub Releases / DMG (with Hardened Runtime + Developer ID Notarization for public builds), not Mac App Store.
- **Remote VM Target**: Google Colab Linux container (`x86_64` + NVIDIA CUDA GPU `T4`, `L4`, `G4`, `A100`, or `H100`), Python `>=3.10`, `uv`, `aria2c`, `zstd`, and `comfycolab` package from `https://github.com/nguyenducvuongg/ComfyUIonColab.git`.
- **Dual Interactive Auth Support**: The client MUST handle both initial `google-colab-cli` OAuth2 copy-paste verification (stored in macOS Keychain under service `google-colab-cli`) and `colab drivemount` browser consent + TTY confirmation (within Colab's `120s` mount timeout) without opening duplicate browser tabs.

## Development Workflow & Quality Gates

- **Knowledge Graph Maintenance**: Whenever code files are modified in this workspace while `graphify-out/` exists, run `/Users/nguyenducvuong/.local/bin/graphify update .` (AST-only, zero API cost).
- **Pre-Implementation PoC Gate**: Before writing production Swift UI/PTY code, validate `google-colab-cli` commands (`new`, `drivemount`, `ssh --proxy-mode`, `sessions`, `status`, `stop`) against a real paid Colab account (`specs/001-comfycolab-macos-v2/quickstart.md`) to lock exact prompt strings.
- **Verification Gate**: Every PR or phase completion MUST run `python3 -m unittest discover -s tests -v` and `swift test` (under `macos/ComfyColab/`) and report exact observed pass/fail outputs; non-automatable GUI/Colab runtime checks MUST be listed explicitly in a verification checklist.

## Governance

This Constitution supersedes ad-hoc design drafts (including v1 standalone bootstrap proposals) across the `ComfyColab` repository. Amendments require an explicit pull request or design-doc update documenting the motivation, version bump rationale (MAJOR for incompatible principle changes, MINOR for new principles/sections, PATCH for clarifications), and migration impact on existing `MyDrive/ComfyUI_Data/` users. All implementation plans (`plan.md`, `tasks.md`, `docs/superpowers/plans/*`) and code reviews MUST verify compliance against Principles I–V before execution or merge.

**Version**: 1.0.0 | **Ratified**: 2026-12-06 | **Last Amended**: 2026-12-06
