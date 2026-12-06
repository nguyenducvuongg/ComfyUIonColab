# Tasks: ComfyColab macOS Native Desktop Application (v2)

**Input**: Design documents from `specs/001-comfycolab-macos-v2/`

**Prerequisites**: [plan.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/plan.md), [spec.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/spec.md), [research.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/research.md), [data-model.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/data-model.md), [contracts/](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/contracts)

**Organization**: Tasks follow TDD where logic is unit-testable and are organized by prioritized user story (`US1`..`US4`) so `US1` + `US2` deliver a complete, safe External-Browser MVP before `US3` (`WKWebView`) and `US4` (`ModelDownloaderSheet`).

## Format: `[ID] [P?] [Story?] Description`

- **[P]**: Can run in parallel (different files, no dependencies on incomplete tasks)
- **[Story]**: User story mapping (`[US1]`, `[US2]`, `[US3]`, `[US4]`)
- Constrained entity fields cite [data-model.md](file:///Users/nguyenducvuong/code/ComfyUIwithColab/ComfyColab/specs/001-comfycolab-macos-v2/data-model.md) explicitly (`Entity.field`)

---

## Phase 1: Empirical PoC & Shared Python Headless Engine

**Purpose**: Lock real `google-colab-cli` prompt strings via PoC and extend the existing `comfycolab` package so the macOS app reuses `MyDrive/ComfyUI_Data/` and all optimization patches.

- [ ] T001 Execute 5-step `google-colab-cli` PoC spike per `specs/001-comfycolab-macos-v2/quickstart.md` and capture verbatim `oauth2` & `drivemount` stdout prompts in `specs/001-comfycolab-macos-v2/research.md`
- [ ] T002 Write failing unit tests for pre-mounted Google Drive detection in `tests/test_comfycolab.py` (`TestHeadlessAndPreMountDrive`)
- [ ] T003 Update `mount_google_drive()` in `comfycolab/environment.py` to accept already-mounted `/content/drive` or `/content/drive/MyDrive` inside SSH sessions without invoking `google.colab.drive`
- [ ] T004 Write failing unit tests for headless mode (`method="None"`), detached ComfyUI process spawn, and structured stage markers in `tests/test_comfycolab.py`
- [ ] T005 Implement `method="None"`, `[COMFYCOLAB_STAGE:*]` emissions, and detached launch helper (`--detach` / `/tmp/comfycolab_server.pid` / `/tmp/comfyui.log`) in `comfycolab/tunnel.py` and `launch_headless()` in `comfycolab/__init__.py`
- [ ] T006 Write failing unit tests for `comfycolab serve-headless` and `comfycolab download` CLI parsing in `tests/test_comfycolab.py`
- [ ] T007 Implement `serve-headless` and `download` subcommands in `comfycolab/cli.py` and create thin launcher `scripts/remote_bootstrap.sh`

**Checkpoint**: `python3 -m unittest discover -s tests -v` passes all 24 existing tests plus new headless/pre-mount/CLI tests.

---

## Phase 2: Foundational macOS SwiftPM Structure & Domain Models

**Purpose**: Establish `ComfyColabCore` SwiftPM library + `XCTest` harness and canonical data types required by all user stories.

- [ ] T008 Create SwiftPM package `macos/ComfyColab/Package.swift`, XcodeGen descriptor `macos/ComfyColab/project.yml`, and non-sandboxed `macos/ComfyColab/Sources/ComfyColabApp/Resources/ComfyColab.entitlements`
- [ ] T009 [P] Write failing unit tests for `AppState`, `GPUConfig`, `AppSettings`, `TelemetrySnapshot`, and `ModelDownloadRequest` validation constraints in `macos/ComfyColab/Tests/ComfyColabCoreTests/ModelsAndStateTests.swift`
- [ ] T010 [P] Implement `AppState`, `DrivePromptKind`, `BootstrapStage`, and `AppError` in `macos/ComfyColab/Sources/ComfyColabCore/Models/AppState.swift` per `data-model.md` (`AppState.bootstrapping`, `AppState.waitingForDriveAuth`, `AppState.reconnecting`, `BootstrapStage`, `AppError`)
- [ ] T011 [P] Implement `GPUConfig` (`data-model.md` `GPUConfig.gpuType`, `GPUConfig.highMem`) in `macos/ComfyColab/Sources/ComfyColabCore/Models/GPUConfig.swift` and `AppSettings` (`data-model.md` `AppSettings.sessionName`, `AppSettings.driveDataPath`, `AppSettings.preferredLocalPort`, `AppSettings.idleStopMinutes`, `AppSettings.openMode`) in `macos/ComfyColab/Sources/ComfyColabCore/Models/AppSettings.swift`
- [ ] T012 [P] Implement `TelemetrySnapshot` (`data-model.md` `TelemetrySnapshot.vramUsedBytes`, `TelemetrySnapshot.vramTotalBytes`, `TelemetrySnapshot.ramUsedBytes`, `TelemetrySnapshot.ramTotalBytes`, `TelemetrySnapshot.queueRunningCount`, `TelemetrySnapshot.queuePendingCount`, `TelemetrySnapshot.idleSeconds`), `ColabSessionRecord`, and `ModelDownloadRequest` (`data-model.md` `ModelDownloadRequest.mode`, `ModelDownloadRequest.url`, `ModelDownloadRequest.folder`, `ModelDownloadRequest.customFilename`, `ModelDownloadRequest.skipExisting`) in `macos/ComfyColab/Sources/ComfyColabCore/Models/TelemetryModels.swift`

**Checkpoint**: `cd macos/ComfyColab && swift test` compiles and passes `ModelsAndStateTests`.

---

## Phase 3: User Story 1 - Khởi chạy GPU & Mở ComfyUI Không Cần Terminal (Priority: P1) 🎯 MVP

**Goal**: Cho phép người dùng kiểm tra/cài đặt môi trường 1-click, chọn GPU, vượt qua 2 luồng xác thực (Colab OAuth + Drive Mount), nối 1 SSH tunnel duy nhất vào `comfycolab serve-headless`, và mở ComfyUI trên trình duyệt mặc định với toàn bộ dữ liệu `MyDrive/ComfyUI_Data/`.

**Independent Test**: Chạy unit tests cho `PreFlightService`, `PTYOutputParser`, `SSHCommandBuilder`, `ColabOrchestrator` với mock PTY/Process; xác nhận UI khởi chạy từ `idle` đến `ready` và mở `http://127.0.0.1:<localPort>`.

### Tests for User Story 1

- [ ] T013 [P] [US1] Write failing unit tests for `PreFlightService` (absolute `colab` path lookup, `id_ed25519` generation, preserving unknown keys in `~/.config/colab-cli/settings.json`) in `macos/ComfyColab/Tests/ComfyColabCoreTests/PreFlightServiceTests.swift`
- [ ] T014 [P] [US1] Write failing unit tests for `PTYOutputParser` (Colab `token_usage=remote` vs `drivemount` Enter/code prompts, no-duplicate-browser rule, `120s` deadline, `[COMFYCOLAB_STAGE:*]`, HTTP 429/503/tier errors) in `macos/ComfyColab/Tests/ComfyColabCoreTests/PTYOutputParserTests.swift`
- [ ] T015 [P] [US1] Write failing unit tests for `SSHCommandBuilder` (absolute `ProxyCommand` path, `-o ExitOnForwardFailure=yes`, free local port probing `8188...8199`) in `macos/ComfyColab/Tests/ComfyColabCoreTests/SSHCommandBuilderTests.swift`
- [ ] T016 [P] [US1] Write failing orchestrator transition tests (`idle -> preFlight -> waitingForColabAuth -> provisioning -> waitingForDriveAuth -> bootstrapping -> ready`) in `macos/ComfyColab/Tests/ComfyColabCoreTests/ColabOrchestratorTests.swift`

### Implementation for User Story 1

- [ ] T017 [P] [US1] Implement `PreFlightService` in `macos/ComfyColab/Sources/ComfyColabCore/Services/PreFlightService.swift` (absolute `colab` search, `uv tool install google-colab-cli`, `ssh-keygen -t ed25519`, atomic `settings.json` update)
- [ ] T018 [P] [US1] Implement `PTYProcessRunner` (`forkpty`, `DispatchSourceRead`, process-group teardown) in `macos/ComfyColab/Sources/ComfyColabCore/Services/PTYProcessRunner.swift` and `PTYOutputParser` in `macos/ComfyColab/Sources/ComfyColabCore/Services/PTYOutputParser.swift`
- [ ] T019 [P] [US1] Implement `SSHCommandBuilder` in `macos/ComfyColab/Sources/ComfyColabCore/Services/SSHCommandBuilder.swift` enforcing `data-model.md` `AppSettings.preferredLocalPort` range probing and `data-model.md` `AppSettings.sessionName`
- [ ] T020 [US1] Implement `ColabOrchestrator` startup/provisioning/auth/bootstrap/stop pipeline in `macos/ComfyColab/Sources/ComfyColabCore/Services/ColabOrchestrator.swift`
- [ ] T021 [US1] Implement `DashboardView`, `AuthPromptSheet`, `LogConsoleView`, and `SettingsView` (with Colab Pro/PAYG disclosure and External Browser launch) in `macos/ComfyColab/Sources/ComfyColabApp/Views/`
- [ ] T022 [US1] Implement `ComfyColabApp.swift` entry point in `macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift`

**Checkpoint**: User Story 1 MVP launches ComfyUI in default browser cleanly using `MyDrive/ComfyUI_Data/`.

---

## Phase 4: User Story 2 - An Toàn Compute Units, Tự Phục Hồi & Nối Lại Phiên (Priority: P1)

**Goal**: Giám sát VRAM/Queue qua HTTP cục bộ mỗi 5s, tự động nối lại SSH tunnel khi rớt mạng/Sleep mà không giết ComfyUI trên VM, hỗ trợ Re-attach phiên cũ khi mở lại app, cảnh báo và tự dừng khi rảnh, và chặn Quit/Sleep.

**Independent Test**: Unit test `TelemetryService`, `IdleWatchdog`, và `ColabOrchestrator` reconnect/re-attach flows; xác minh bộ đếm idle tạm dừng khi `.reconnecting`, gửi cảnh báo trước 2 phút, và chờ process SSH cũ thoát hẳn trước khi nối lại.

### Tests for User Story 2

- [ ] T023 [P] [US2] Write failing tests for `/system_stats` & `/queue` decoding, 3-failure reconnect trigger, and `IdleWatchdog` (queue reset, pause while `.reconnecting`, 2-minute warning, threshold trigger) in `macos/ComfyColab/Tests/ComfyColabCoreTests/TelemetryAndWatchdogTests.swift`
- [ ] T024 [US2] Add failing unit tests for Re-attach (`colab sessions`/`sessions.json` + `colab status`) and single-connection reconnect teardown race in `macos/ComfyColab/Tests/ComfyColabCoreTests/ColabOrchestratorTests.swift`

### Implementation for User Story 2

- [ ] T025 [P] [US2] Implement `TelemetryService` (5s poll over `127.0.0.1:<localPort>`) in `macos/ComfyColab/Sources/ComfyColabCore/Services/TelemetryService.swift` populating `data-model.md` `TelemetrySnapshot`
- [ ] T026 [P] [US2] Implement `IdleWatchdog` in `macos/ComfyColab/Sources/ComfyColabCore/Services/IdleWatchdog.swift` honoring `data-model.md` `AppSettings.idleStopMinutes` and `TelemetrySnapshot.idleSeconds`
- [ ] T027 [US2] Extend `ColabOrchestrator` in `macos/ComfyColab/Sources/ComfyColabCore/Services/ColabOrchestrator.swift` with `reattachIfAvailable()`, `reconnectTunnel()` (full teardown + 2s cooldown), and `IdleWatchdog` + `UNUserNotificationCenter` wiring
- [ ] T028 [US2] Implement `MenuBarView.swift` in `macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift` and `AppDelegate.swift` (Quit interception & `NSWorkspace.willSleepNotification`) in `macos/ComfyColab/Sources/ComfyColabApp/App/AppDelegate.swift`

**Checkpoint**: User Stories 1 AND 2 together form a production-safe External-Browser MVP with full Compute Units protection.

---

## Phase 5: User Story 3 - Không Gian Làm Việc ComfyUI Tích Hợp Trên Desktop (Priority: P2)

**Goal**: Cung cấp cửa sổ `WKWebView` tích hợp hoàn chỉnh cho ComfyUI (upload file, JS alert/confirm/prompt cho workflow, tải `blob:` & file đầu ra về Downloads chống trùng tên, kéo-thả, phím tắt Edit) kèm nút chuyển nhanh sang trình duyệt ngoài.

**Independent Test**: Unit test `WebViewPolicy` (navigation download detection, `blob:` decision, collision-safe Downloads URL resolution) và kiểm chứng tương tác trong cửa sổ `WKWebView`.

### Tests for User Story 3

- [ ] T029 [P] [US3] Write failing unit tests for `WebViewNavigationHelper` (`shouldPerformDownload`, MIME fallback, collision-safe destination path generation) in `macos/ComfyColab/Tests/ComfyColabCoreTests/WebViewPolicyTests.swift`

### Implementation for User Story 3

- [ ] T030 [US3] Extract pure policy/filename-collision helper `WebViewNavigationHelper` in `macos/ComfyColab/Sources/ComfyColabCore/Services/WebViewNavigationHelper.swift`
- [ ] T031 [US3] Implement `ComfyWebView.swift` (`NSViewRepresentable`, `WKUIDelegate` `runOpenPanelWith` & JS panels, `WKNavigationDelegate`, `WKDownloadDelegate`, drag-drop, external browser fallback button) in `macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyWebView.swift` and wire `AppSettings.openMode` toggle in `DashboardView.swift`

**Checkpoint**: Embedded workspace handles all ComfyUI file dialogs, workflow prompts, and downloads cleanly.

---

## Phase 6: User Story 4 - Tải Mô Hình AI Nhanh Vào Google Drive Từ Ứng Dụng (Priority: P3)

**Goal**: Tích hợp giao diện tải model đơn lẻ & hàng loạt ngay trong app macOS, gọi thẳng `comfycolab download` trên VM vào `MyDrive/ComfyUI_Data/models/` mà không làm lộ token và không gây lỗi `HTTP 429` SSH concurrency.

**Independent Test**: Unit test `ModelDownloadCommandBuilder` (token redaction, single vs batch args, ControlMaster / single-session serialization) và kiểm chứng UI `ModelDownloaderSheet`.

### Tests for User Story 4

- [ ] T032 [P] [US4] Write failing tests for `ModelDownloadRequest` command assembly, token sanitization, and folder normalization invocation in `macos/ComfyColab/Tests/ComfyColabCoreTests/SSHCommandBuilderTests.swift`

### Implementation for User Story 4

- [ ] T033 [US4] Add `runModelDownload(_ request: ModelDownloadRequest)` to `ColabOrchestrator.swift` using SSH `ControlMaster` multiplexing (or serialized pause/resume tunnel fallback) respecting `data-model.md` `ModelDownloadRequest`
- [ ] T034 [US4] Implement `ModelDownloaderSheet.swift` in `macos/ComfyColab/Sources/ComfyColabApp/Views/ModelDownloaderSheet.swift` and wire toolbar entry in `DashboardView.swift`

**Checkpoint**: All 4 user stories (`US1`..`US4`) independently functional.

---

## Phase 7: Polish, Verification & Release Packaging

**Purpose**: Cross-cutting verification, knowledge graph sync, and macOS `.app`/DMG packaging.

- [ ] T035 [P] Run full Python test suite (`python3 -m unittest discover -s tests -v`) and full Swift test suite (`cd macos/ComfyColab && swift test`)
- [ ] T036 [P] Refresh Graphify AST knowledge graph after code changes via `/Users/nguyenducvuong/.local/bin/graphify update .`
- [ ] T037 Build Release `.app` archive via `xcodebuild`, verify non-sandboxed execution across `quickstart.md` E2E scenarios, and document Developer ID + Notarization DMG signing steps in `README.md`

---

## Dependencies & Execution Order

- **Phase 1 (PoC & Python Engine)**: T001 (PoC) → T002–T007 (Python headless & bootstrapper). Must complete T001 before finalizing `PTYOutputParser` regexes in T018.
- **Phase 2 (Foundational Swift)**: T008 → T009–T012 (`Models` can run in parallel `[P]`). Blocks all Swift UI/Service stories.
- **Phase 3 (`US1` — P1 MVP)**: Depends on Phase 1 & Phase 2. T017, T018, T019 run in parallel `[P]`, converging in T020 (`ColabOrchestrator`), then T021–T022.
- **Phase 4 (`US2` — P1 Safety)**: Depends on `US1` orchestrator & telemetry contract. T025 & T026 run in parallel `[P]`, then T027–T028.
- **Phase 5 (`US3` — P2 WebView)**: Depends on `US1` (`ready(localURL:)`). Can proceed in parallel with `US4`.
- **Phase 6 (`US4` — P3 Downloader)**: Depends on `US1` SSH session + Phase 1 `comfycolab download`.
- **Phase 7 (Polish)**: Depends on all selected stories completing.

## Implementation Strategy

- **MVP First**: Ship Phase 1 + Phase 2 + `US1` + `US2` (External Browser mode) to deliver 100% of Zero-Terminal Colab orchestration, `MyDrive/ComfyUI_Data` parity, detached server survival, and Compute Units safety without waiting on WebKit edge cases.
- **Incremental Delivery**: Add `US3` (`WKWebView`) and `US4` (`ModelDownloaderSheet`) as additive, independently testable slices.
