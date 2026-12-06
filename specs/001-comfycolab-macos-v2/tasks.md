# Tasks: ComfyColab macOS Native Desktop Application (v2)

**Input**: Design documents from `specs/001-comfycolab-macos-v2/`

**Prerequisites**: [plan.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/plan.md), [spec.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/spec.md), [research.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/research.md), [data-model.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/data-model.md), [contracts/](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/contracts)

**Organization**: Tasks follow TDD where logic is unit-testable and are organized by prioritized user story (`US1`..`US4`) inside `v2-macos-app/`, keeping `v1-colab-notebook/` untouched.

## Format: `[ID] [P?] [Story?] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: User story mapping (`[US1]`, `[US2]`, `[US3]`, `[US4]`)
- Constrained entity fields cite [data-model.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/data-model.md) explicitly (`Entity.field`)

---

## Phase 1: Empirical PoC & Shared Python Headless Engine (`v2-macos-app/`)

**Purpose**: Lock real `google-colab-cli==0.8.1` prompt strings via PoC and extend `v2-macos-app/comfycolab` so the macOS app reuses `MyDrive/ComfyUI_Data/` and all optimization patches.

- [x] T001 Install `google-colab-cli==0.8.1`, verify SSH Ed25519 + `settings.json`, and capture verbatim `oauth2` & `drivemount` stdout prompts in `specs/001-comfycolab-macos-v2/research.md`
- [ ] T002 Write failing unit tests for pre-mounted Google Drive detection in `v2-macos-app/tests/test_comfycolab.py` (`TestHeadlessAndPreMountDrive`)
- [ ] T003 Update `mount_google_drive()` in `v2-macos-app/comfycolab/environment.py` to accept already-mounted `/content/drive` or `/content/drive/MyDrive` inside SSH sessions without invoking `google.colab.drive`
- [ ] T004 Write failing unit tests for headless mode (`method="None"`), detached ComfyUI process spawn, and structured stage markers in `v2-macos-app/tests/test_comfycolab.py`
- [ ] T005 Implement `method="None"`, `[COMFYCOLAB_STAGE:*]` emissions, and detached launch helper (`--detach` / `/tmp/comfycolab_server.pid` / `/tmp/comfyui.log`) in `v2-macos-app/comfycolab/tunnel.py` and `launch_headless()` in `v2-macos-app/comfycolab/__init__.py`
- [ ] T006 Write failing unit tests for `comfycolab serve-headless` and `comfycolab download` CLI parsing in `v2-macos-app/tests/test_comfycolab.py`
- [ ] T007 Implement `serve-headless` and `download` subcommands in `v2-macos-app/comfycolab/cli.py` and create thin launcher `v2-macos-app/scripts/remote_bootstrap.sh`

**Checkpoint**: `cd v2-macos-app && python3 -m unittest discover -s tests -v` passes all 24 existing tests plus new headless/pre-mount/CLI tests.

---

## Phase 2: Foundational macOS SwiftPM Structure & Domain Models

**Purpose**: Establish `ComfyColabCore` SwiftPM library + `XCTest` harness and canonical data types required by all user stories.

- [ ] T008 Create SwiftPM package `v2-macos-app/macos/ComfyColab/Package.swift`, `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Resources/Info.plist`, and non-sandboxed `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Resources/ComfyColab.entitlements`
- [ ] T009 [P] Write failing unit tests for `AppState`, `GPUConfig`, `AppSettings`, `AppStrings`, `TelemetrySnapshot`, and `ModelDownloadRequest` validation constraints in `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/ModelsAndStateTests.swift`
- [ ] T010 [P] Implement `AppState`, `DrivePromptKind`, `BootstrapStage`, and `AppError` in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Models/AppState.swift` per `data-model.md` (`AppState.bootstrapping`, `AppState.waitingForDriveAuth`, `AppState.reconnecting`, `BootstrapStage`, `AppError`)
- [ ] T011 [P] Implement `GPUConfig` (`data-model.md` `GPUConfig.gpuType`, `GPUConfig.highMem`) in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Models/GPUConfig.swift`, `AppSettings` (`data-model.md` `AppSettings.sessionName`, `AppSettings.driveDataPath`, `AppSettings.preferredLocalPort`, `AppSettings.idleStopMinutes`, `AppSettings.openMode`, `AppSettings.language`) in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Models/AppSettings.swift`, and `AppStrings` (VI primary / EN secondary) in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Models/AppStrings.swift`
- [ ] T012 [P] Implement `TelemetrySnapshot` (`data-model.md` `TelemetrySnapshot.vramUsedBytes`, `TelemetrySnapshot.vramTotalBytes`, `TelemetrySnapshot.ramUsedBytes`, `TelemetrySnapshot.ramTotalBytes`, `TelemetrySnapshot.queueRunningCount`, `TelemetrySnapshot.queuePendingCount`, `TelemetrySnapshot.idleSeconds`), `ColabSessionRecord`, and `ModelDownloadRequest` (`data-model.md` `ModelDownloadRequest.mode`, `ModelDownloadRequest.url`, `ModelDownloadRequest.folder`, `ModelDownloadRequest.customFilename`, `ModelDownloadRequest.skipExisting`) in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Models/TelemetryModels.swift`

**Checkpoint**: `cd v2-macos-app/macos/ComfyColab && swift test` compiles and passes `ModelsAndStateTests`.

---

## Phase 3: User Story 1 - Khởi chạy GPU & Mở ComfyUI Không Cần Terminal (Priority: P1) 🎯 MVP

**Goal**: Cho phép người dùng kiểm tra/cài đặt môi trường 1-click, chọn GPU, vượt qua 2 luồng xác thực (Colab OAuth + Drive Mount), nối 1 SSH tunnel duy nhất vào `comfycolab serve-headless`, và mở ComfyUI trên trình duyệt mặc định với toàn bộ dữ liệu `MyDrive/ComfyUI_Data/`.

**Independent Test**: Chạy unit tests cho `PreFlightService`, `PTYOutputParser`, `SSHCommandBuilder`, `ColabOrchestrator` với mock PTY/Process; xác nhận UI Dark Mode Liquid Glass tiếng Việt khởi chạy từ `idle` đến `ready` và mở `http://127.0.0.1:<localPort>`.

### Tests for User Story 1

- [ ] T013 [P] [US1] Write failing unit tests for `PreFlightService` in `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/PreFlightServiceTests.swift`
- [ ] T014 [P] [US1] Write failing unit tests for `PTYOutputParser` (`colab-cli==0.8.1` verbatim prompts, no-duplicate-browser rule, `120s` deadline, `[COMFYCOLAB_STAGE:*]`, HTTP 429/503/tier errors) in `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/PTYOutputParserTests.swift`
- [ ] T015 [P] [US1] Write failing unit tests for `SSHCommandBuilder` (`ProxyCommand`, `--force`, `-o ExitOnForwardFailure=yes`, port probing `8188...8199`) in `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/SSHCommandBuilderTests.swift`
- [ ] T016 [P] [US1] Write failing orchestrator transition tests in `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/ColabOrchestratorTests.swift`

### Implementation for User Story 1

- [ ] T017 [P] [US1] Implement `PreFlightService` in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/PreFlightService.swift`
- [ ] T018 [P] [US1] Implement `PTYProcessRunner` and `PTYOutputParser` in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/`
- [ ] T019 [P] [US1] Implement `SSHCommandBuilder` in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/SSHCommandBuilder.swift` enforcing `data-model.md` `AppSettings.preferredLocalPort` and `AppSettings.sessionName`
- [ ] T020 [US1] Implement `ColabOrchestrator` startup/provisioning/auth/bootstrap/stop pipeline in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/ColabOrchestrator.swift`
- [ ] T021 [US1] Implement `LiquidGlassTheme.swift` (Dark Mode Only + macOS 26+ Liquid Glass + macOS 14–15 material fallback) and `DashboardView`, `AuthPromptSheet`, `LogConsoleView`, `SettingsView` (VI primary / EN secondary) in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/`
- [ ] T022 [US1] Implement `ComfyColabApp.swift` entry point in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift`

**Checkpoint**: User Story 1 MVP launches ComfyUI in default browser cleanly using `MyDrive/ComfyUI_Data/`.

---

## Phase 4: User Story 2 - An Toàn Compute Units, Tự Phục Hồi & Nối Lại Phiên (Priority: P1)

**Goal**: Giám sát VRAM/Queue qua HTTP cục bộ mỗi 5s, tự động nối lại SSH tunnel (`--force`) khi rớt mạng/Sleep mà không giết ComfyUI trên VM, hỗ trợ Re-attach phiên cũ, cảnh báo và tự dừng khi rảnh, và chặn Quit/Sleep.

### Tests for User Story 2

- [ ] T023 [P] [US2] Write failing tests for `/system_stats` & `/queue` decoding and `IdleWatchdog` in `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/TelemetryAndWatchdogTests.swift`
- [ ] T024 [US2] Add failing unit tests for Re-attach (`colab sessions`/`sessions.json`) and reconnect teardown race in `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/ColabOrchestratorTests.swift`

### Implementation for User Story 2

- [ ] T025 [P] [US2] Implement `TelemetryService` in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/TelemetryService.swift` populating `data-model.md` `TelemetrySnapshot`
- [ ] T026 [P] [US2] Implement `IdleWatchdog` in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/IdleWatchdog.swift` honoring `data-model.md` `AppSettings.idleStopMinutes` and `TelemetrySnapshot.idleSeconds`
- [ ] T027 [US2] Extend `ColabOrchestrator` in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/ColabOrchestrator.swift` with `reattachIfAvailable()`, `reconnectTunnel()`, and `IdleWatchdog` + `UNUserNotificationCenter` wiring
- [ ] T028 [US2] Implement Liquid Glass `MenuBarView.swift` and `AppDelegate.swift` (Dark Aqua enforcement, Quit interception, `NSWorkspace.willSleepNotification`) in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/`

**Checkpoint**: User Stories 1 AND 2 together form a production-safe External-Browser MVP with full Compute Units protection.

---

## Phase 5: User Story 3 - Không Gian Làm Việc ComfyUI Tích Hợp Trên Desktop (Priority: P2)

**Goal**: Cung cấp cửa sổ `WKWebView` tích hợp hoàn chỉnh cho ComfyUI (`WKUIDelegate`, `WKDownloadDelegate`, drag-drop, phím tắt Edit) kèm thanh công cụ Liquid Glass và nút chuyển nhanh sang trình duyệt ngoài.

### Tests for User Story 3

- [ ] T029 [P] [US3] Write failing unit tests for `WebViewNavigationHelper` in `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/WebViewPolicyTests.swift`

### Implementation for User Story 3

- [ ] T030 [US3] Implement `WebViewNavigationHelper` in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabCore/Services/WebViewNavigationHelper.swift`
- [ ] T031 [US3] Implement `ComfyWebView.swift` (`WKUIDelegate` OpenPanel & JS dialogs, `WKNavigationDelegate`, `WKDownloadDelegate`, drag-drop, external browser button) and wire `AppSettings.openMode` toggle in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/`

---

## Phase 6: User Story 4 - Tải Mô Hình AI Nhanh Vào Google Drive Từ Ứng Dụng (Priority: P3)

**Goal**: Tích hợp giao diện tải model Liquid Glass ngay trong app macOS, gọi thẳng `comfycolab download` trên VM vào `MyDrive/ComfyUI_Data/models/` mà không làm lộ token và không gây lỗi `HTTP 429`.

### Tests for User Story 4

- [ ] T032 [P] [US4] Write failing tests for `ModelDownloadRequest` command assembly & token redaction in `v2-macos-app/macos/ComfyColab/Tests/ComfyColabCoreTests/SSHCommandBuilderTests.swift`

### Implementation for User Story 4

- [ ] T033 [US4] Add `runModelDownload(_ request: ModelDownloadRequest)` to `ColabOrchestrator.swift` respecting `data-model.md` `ModelDownloadRequest`
- [ ] T034 [US4] Implement `ModelDownloaderSheet.swift` in `v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/ModelDownloaderSheet.swift` and wire toolbar entry in `DashboardView.swift`

---

## Phase 7: Polish, Verification & Release Packaging

- [ ] T035 [P] Create `v2-macos-app/macos/ComfyColab/scripts/build_app.sh` and assemble/sign non-sandboxed `build/ComfyColab.app`
- [ ] T036 [P] Run full Python test suites (`v1` and `v2`) + `swift test` and refresh Graphify AST graph via `/Users/nguyenducvuong/.local/bin/graphify update .`
- [ ] T037 Update `v2-macos-app/README.md` with macOS Liquid Glass app setup, first-time Google OAuth flow, Colab Pro requirement, and Gatekeeper instructions
