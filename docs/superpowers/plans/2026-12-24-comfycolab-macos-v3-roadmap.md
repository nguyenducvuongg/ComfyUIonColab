# ComfyColab macOS App v3.0 Implementation Plan

> **For agentic workers:** REQUIRED SUB-SKILL: Use superpowers:executing-plans to implement this plan phase-by-phase with TDD and strict concurrency verification.

**Goal:** Refactor `ComfyColab_App` for maintainability, surface optimization levers directly in the macOS UI, add an interactive SSH-multiplexed Google Drive Explorer, and add a pre-connect LoRA Training Studio supporting both `Ostris AI-Toolkit` and `Kohya_ss`.

**Architecture:** Thin SwiftUI control plane (`ComfyColabApp`) + `ComfyColabCore` services driving a single multiplexed OpenSSH `colab ssh --proxy-mode` tunnel (`ControlMaster` + `-L 8188` web + `-L 8199` telemetry) into the `comfycolab` Python engine on Google Colab.

**Tech Stack:** Swift 5.9 (`SWIFT_STRICT_CONCURRENCY=complete`), SwiftUI (`swiftui-flx`), Python 3.10+, `uv`, OpenSSH `ControlMaster`.

**Spec:** [`docs/superpowers/specs/2026-12-24-comfycolab-macos-v3-roadmap-design.md`](../specs/2026-12-24-comfycolab-macos-v3-roadmap-design.md)

## Global Constraints

- Single source of truth under `MyDrive/ComfyUI_Data/`.
- At most one active `colab ssh --proxy-mode` tunnel per runtime (`ExitOnForwardFailure=yes`, absolute `colab` binary path).
- App Sandbox stays disabled (`com.apple.security.app-sandbox = false`).
- All existing Python (`54+` in `ComfyColab_App`, `27+` in `comfyColab_Notebook`) and Swift (`104+`) tests must continue to pass.
- Update `graphify-out/` (`graphify update .`) after code modifications.

---

## Phase 1: Maintenance, Modularization, ControlMasterExecutor & CI

- [x] **1.1** Wrap `sqlite3.connect` handles with `contextlib.closing(...)` in `ComfyColab_App/tests/test_comfycolab.py` and `comfyColab_Notebook/tests/test_comfycolab.py` to eliminate `ResourceWarning`.
- [x] **1.2** Add Python contract tests validating `config/model_folders.json` <-> `ModelDownloadRequest.canonicalFolders` and `bash -n scripts/remote_bootstrap.sh`.
- [x] **1.3** Split `ColabOrchestrator.swift` into domain files (`+Accounts.swift`, `+SessionStop.swift`, `+ModelDownload.swift`) without breaking public API.
- [x] **1.4** Implement `ControlMasterExecutor.swift` (non-PTY `Process` executor) + `ControlMasterExecutorTests.swift`.
- [x] **1.5** Split `DashboardView.swift` into `Views/Overview/*.swift` and split `ComfyWebView.swift` into `ComfyWebViewModel.swift`, `ComfyHostingWKWebView.swift`, `ComfyReelPopoutView.swift`.
- [x] **1.6** Update `.github/workflows/ci.yml` with `bash -n`, `-W default::ResourceWarning`, and macOS `swift test` job.
- [x] **1.7** Verify Phase 1 (Python tests, Swift strict-concurrency tests, `xcodegen` / `build_app.sh`).

## Phase 2: Visible In-App Optimization Suite

- [x] **2.1** Add `BootProfile`, `VRAMOptimizationPreset`, and `enableSageAttention` to `AppSettings.swift` with backward-compatible decoding.
- [x] **2.2** Wire VRAM preset flags and `--enable-sageattention` through `SSHCommandBuilder.swift`, `remote_bootstrap.sh`, `cli.py`, `__init__.py`, and `environment.py`.
- [x] **2.3** Create `BootStageProfiler.swift` and `OptimizationAdvisor.swift` (`StorageHealthSnapshot`, `OptimizationHint`, CU/h estimates).
- [x] **2.4** Implement `inspect_storage_health` / `cleanup_junk_and_caches` in `storage.py` and `doctor --storage` / `cleanup` in `cli.py`, plus `ColabOrchestrator+Optimization.swift`.
- [x] **2.5** Build visible optimization UI (`OptimizationAdvisorCard.swift`, Boot Profile & VRAM Preset controls, stage timing chips, Storage Health + 1-click Cleanup) and add VI/EN strings.
- [x] **2.6** Add unit tests (`OptimizationAdvisorTests.swift`, `BootStageProfilerTests.swift`, Python cleanup/storage tests) and verify Phase 2.

## Phase 3: Interactive Google Drive Explorer

- [x] **3.1** Create `ComfyColab_App/comfycolab/drive_fs.py` with path-traversal/symlink/zip-slip/protected-path guards and wire `drive-fs` into `cli.py`.
- [x] **3.2** Add `ComfyColab_App/tests/test_drive_fs.py` and verify security & streaming behaviors.
- [x] **3.3** Create `DriveModels.swift`, `DriveFileService.swift`, and `DriveFileServiceTests.swift`, integrated with `ColabOrchestrator`.
- [x] **3.4** Add `DashboardSection.drive` and build `DriveExplorerView.swift` (lazy tree, drag-and-drop upload, image preview, live text/caption editor, download, rename/move/delete, dataset quick-select).
- [x] **3.5** Verify Phase 3 (Python & Swift test suites + build).

## Phase 4: LoRA Training Studio (`AI-Toolkit` + `Kohya_ss`)

- [x] **4.1** Create `SessionMode.swift` (`SessionKind`, `LoRATrainingEngine`, `LoRAModelFamily`, `LoRATrainingConfig`, `SessionMode`) and update `AppState.swift`, `PTYOutputParser.swift`, `TelemetryModels.swift`.
- [x] **4.2** Create `telemetry_agent.py` (stdlib HTTP `:8199` reporting `/health`, `/system_stats`, `/queue` + `training_status`) and `training.py` (isolated `uv` venvs for `AI-Toolkit` & `Kohya_ss`, atomic NVMe->Drive sync & `.safetensors` export to `models/loras/`).
- [x] **4.3** Wire `serve-training` in `cli.py` and `--session-mode`/`--training-engine`/reattach metadata detection in `remote_bootstrap.sh`.
- [x] **4.4** Update `SSHCommandBuilder.swift`, `TelemetryService.swift`, `URLSessionHealthProbe`, and `ColabOrchestrator.swift` for dual `-L` forwarding, Training Guard, and Auto-Stop on Complete.
- [x] **4.5** Create `SessionModeCard.swift`, adapt `ComfyWebView.swift`, `OverviewHeroCard.swift`, `OptimizationAdvisor.swift`, and add VI/EN strings.
- [x] **4.6** Add `test_training.py` and `LoRATrainingTests.swift`, run full Python/Swift/secret-scan/build verification, and run `graphify update .`.
