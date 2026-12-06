# Graph Report - ComfyColab  (2026-12-07)

## Corpus Check
- 84 files · ~110,749 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 1996 nodes · 4581 edges · 91 communities (50 shown, 41 thin omitted)
- Extraction: 91% EXTRACTED · 9% INFERRED · 0% AMBIGUOUS · INFERRED: 403 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `86d670ed`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- json
- shutil
- os
- v1-colab-notebook/tests/test_comfycolab.py
- v1-colab-notebook/comfycolab/tunnel.py
- AppStringKey
- steps
- MockTunnelFactory
- shutil
- PTYSessionState
- PreFlightService
- AppController
- TelemetryService
- BootstrapStage
- PTYOutputParser
- v2-macos-app/comfycolab/downloader.py
- v2-macos-app/comfycolab/ssh_tunnel.py
- common.sh
- v1-colab-notebook/comfycolab/ssh_tunnel.py
- steps
- subprocess
- IdleWatchdogMonitoring
- ModelDownloaderSheet
- .text
- .establishTunnelAndBootstrap
- DashboardView
- ComfyWebViewModel
- IdleWatchdog
- AppLanguage
- WebViewNavigationHelper
- AppState
- .startSteadyStateMonitoring
- NotifyingIdleWatchdogAdapter
- Coordinator
- SSHCommandBuilder
- markdown_sections.py
- Equatable
- AppSettings
- Foundation
- View
- TelemetrySnapshot
- URL
- v2-macos-app/tests/test_comfycolab.py
- MenuBarStatusLabel
- TestHeadlessAndPreMountDrive
- .buildTunnelArguments
- SettingsView
- .startMonitoring
- URL
- AppError
- LogConsoleView
- CodingKeys
- LiquidGlassContainer
- v2-macos-app/comfycolab/patches.py
- ModelDownloadError
- GPUType
- TestSSHTailscaleAndLocalConnect
- TestSSHTailscaleAndLocalConnect
- TestRequirementFiltersPixaromaAndBackup
- MenuBarView
- TestRequirementFiltersPixaromaAndBackup
- TestConfigAndNotebooks
- TestStorageAndSymlinks
- WebViewNavigationDecision
- TestConfigAndNotebooks
- TestStorageAndSymlinks
- TestDownloaderAndCuda
- AppLanguage
- remote_bootstrap.sh
- PackageDescription
- build_app.sh
- comfycolab
- comfycolab
- MockTelemetryHTTPFetcher
- TestDownloaderAndCuda
- .stopSession

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 210 edges
2. `ColabOrchestrator` - 108 edges
3. `DashboardView` - 40 edges
4. `TelemetrySnapshot` - 39 edges
5. `AppController` - 37 edges
6. `MockTunnelFactory` - 36 edges
7. `AppState` - 34 edges
8. `ModelDownloaderSheet` - 33 edges
9. `PTYOutputParser` - 32 edges
10. `AppSettings` - 32 edges

## Surprising Connections (you probably didn't know these)
- `.idleAndUptimeCard` --references--> `AppController`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.metricsCard` --references--> `AppController`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/AuthPromptSheet.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.sidebarContent` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift

## Import Cycles
- None detected.

## Communities (91 total, 41 thin omitted)

### Community 0 - "json"
Cohesion: 0.07
Nodes (17): main(), run_doctor(), load_model_subfolders(), filter_torch_requirements(), find_tcmalloc_path(), _get_gpu_compute_capability(), get_pytorch_cuda_index_url(), install_comfyui_requirements() (+9 more)

### Community 1 - "shutil"
Cohesion: 0.10
Nodes (16): build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key(), _sync_remote_outputs_loop() (+8 more)

### Community 2 - "os"
Cohesion: 0.12
Nodes (12): _iter_backup_files(), load_model_subfolders(), _compute_requirements_stamp(), _prepare_drive_data_dir(), cleanup_duplicate_encoded_files(), _ensure_symlink(), _flatten_directory_safely(), migrate_and_flatten_storage() (+4 more)

### Community 4 - "v1-colab-notebook/comfycolab/tunnel.py"
Cohesion: 0.07
Nodes (18): get_colab_secret(), _get_tokens_path(), resolve_ssh_keys(), resolve_tailscale_auth_key(), stop_ssh_tunnel_processes(), build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel() (+10 more)

### Community 5 - "AppStringKey"
Cohesion: 0.01
Nodes (204): AppStringKey, activeSessionNotice, appName, appSubtitle, authNoURLHint, authTimeoutWarning, cancelButton, colabAuthCodePlaceholder (+196 more)

### Community 6 - "steps"
Cohesion: 0.10
Nodes (20): jobs, verify-python, python-version, version-dir, name, on, pull_request, push (+12 more)

### Community 7 - "MockTunnelFactory"
Cohesion: 0.08
Nodes (19): AsyncSessionDiscovery, ColabOrchestratorTests, InlineIdleWatchdog, InlineTelemetryMonitor, LockedRecorder, .events, .sentInputs, .spawnedCommands (+11 more)

### Community 8 - "shutil"
Cohesion: 0.04
Nodes (42): _compute_requirements_stamp(), create_compact_nodes_backup(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url() (+34 more)

### Community 9 - "PTYSessionState"
Cohesion: 0.07
Nodes (14): DarwinPTYHandle, .processIdentifier, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed, invalidUTF8Input (+6 more)

### Community 10 - "PreFlightService"
Cohesion: 0.09
Nodes (14): AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL (+6 more)

### Community 11 - "AppController"
Cohesion: 0.11
Nodes (8): AppController, ComfyColabApp, .body, MenuBarStatusLabel, .body, .compactLabel, .iconName, .preFlightCard

### Community 12 - "TelemetryService"
Cohesion: 0.13
Nodes (8): TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryService, TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload, URLSessionTelemetryFetcher

### Community 13 - "BootstrapStage"
Cohesion: 0.10
Nodes (20): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+12 more)

### Community 14 - "PTYOutputParser"
Cohesion: 0.13
Nodes (6): ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYOutputParserTests

### Community 15 - "v2-macos-app/comfycolab/downloader.py"
Cohesion: 0.06
Nodes (23): download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders(), run_downloader_ui() (+15 more)

### Community 16 - "v2-macos-app/comfycolab/ssh_tunnel.py"
Cohesion: 0.08
Nodes (17): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+9 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "v1-colab-notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.08
Nodes (17): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+9 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "subprocess"
Cohesion: 0.04
Nodes (49): create_compact_nodes_backup(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url(), install_custom_nodes_requirements() (+41 more)

### Community 22 - "ModelDownloaderSheet"
Cohesion: 0.10
Nodes (19): .body, LiquidGlassPalette, .heroStatusCard, ModelDownloaderSheet, .accentColor, .batchEntryCount, .batchModeCard, .credentialsAndOptionsCard (+11 more)

### Community 23 - ".text"
Cohesion: 0.09
Nodes (22): AuthPromptPresentation, colabOAuth, driveMount, .id, AuthPromptSheet, .authURL, .codePlaceholder, .footerActionsView (+14 more)

### Community 24 - ".establishTunnelAndBootstrap"
Cohesion: 0.17
Nodes (3): .reattachBannerCard, ColabOrchestrator, .canForceStopRemoteRuntime

### Community 25 - "DashboardView"
Cohesion: 0.10
Nodes (14): DashboardView, .activeEmbeddedWorkspaceURL, .activeReconnectAttempt, .authPresentation, .gpuConfigurationCard, .isSessionBusy, .isStoppingExistingSession, .language (+6 more)

### Community 26 - "ComfyWebViewModel"
Cohesion: 0.10
Nodes (8): ComfyWebView, .body, .endpointPill, .glassToolbar, .resetZoomButton, .webSurface, ComfyWebViewModel, .zoomPercentageText

### Community 27 - "IdleWatchdog"
Cohesion: 0.15
Nodes (6): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop, TelemetryAndWatchdogTests

### Community 28 - "AppLanguage"
Cohesion: 0.13
Nodes (12): DashboardSection, .id, logs, overview, .symbolName, workspace, .sidebarContent, LogFilterLevel (+4 more)

### Community 30 - "AppState"
Cohesion: 0.10
Nodes (16): .accentColor, .macroStageIndex, .symbolName, AppState, bootstrapping, error, .hasRemoteRuntime, idle (+8 more)

### Community 31 - ".startSteadyStateMonitoring"
Cohesion: 0.21
Nodes (6): TaskBag, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator, PTYHandleProtocol

### Community 34 - "Coordinator"
Cohesion: 0.15
Nodes (4): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator

### Community 36 - "markdown_sections.py"
Cohesion: 0.14
Nodes (8): _anchor(), _link_labels(), _main(), replace_section(), SectionCandidate, SectionDiagnostic, SectionReplacementError, validate_section_selector()

### Community 37 - "Equatable"
Cohesion: 0.28
Nodes (5): DiscoverySource, cli, sessionsJson, ModelDownloadRequest, .isValid

### Community 38 - "AppSettings"
Cohesion: 0.22
Nodes (4): .isDrivePathValid, .isSessionNameValid, AppSettings, .localPortProbeRange

### Community 39 - "Foundation"
Cohesion: 0.07
Nodes (14): AppKit, Combine, ComfyColabCore, Darwin, Foundation, SwiftUI, UserNotifications, AppDelegate (+6 more)

### Community 41 - "View"
Cohesion: 0.25
Nodes (5): LiquidGlassButtonModifier, LiquidGlassCardModifier, LiquidGlassFallbackButtonStyle, LiquidGlassPillModifier, View

### Community 42 - "TelemetrySnapshot"
Cohesion: 0.13
Nodes (12): TelemetrySnapshot, .hasActiveQueueWork, .ramUsageRatio, .vramUsageRatio, .ramTotalGB, .ramTotalMB, .ramUsedGB, .ramUsedMB (+4 more)

### Community 43 - "URL"
Cohesion: 0.13
Nodes (15): ColabSessionRecord, .name, BrowserOpening, ColabSessionDiscovery, CommandTimeoutError, timedOut, CommandTimeoutExecutor, LocalHealthProbing (+7 more)

### Community 45 - "MenuBarStatusLabel"
Cohesion: 0.25
Nodes (3): LiquidGlassFormatters, .idleAndUptimeCard, .metricsCard

### Community 46 - "TestHeadlessAndPreMountDrive"
Cohesion: 0.06
Nodes (15): _get_preferred_backup_path(), launch_headless(), _is_pid_alive(), _read_pid_file(), run_sync_daemons(), _server_alive(), start_custom_nodes_backup_daemon(), _sync_worker() (+7 more)

### Community 48 - "SettingsView"
Cohesion: 0.11
Nodes (15): .runtimePreferencesCard, .workspaceEmptyOrExternalView, SettingsView, .appAndSafetySectionCard, .body, .colabSectionCard, .disclosureCard, .footerBar (+7 more)

### Community 51 - "AppError"
Cohesion: 0.14
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 52 - "LogConsoleView"
Cohesion: 0.19
Nodes (7): .collapsibleLogSection, LogConsoleView, .body, .filteredEntries, .language, .logBodyContainer, .toolbarHeader

### Community 53 - "CodingKeys"
Cohesion: 0.15
Nodes (12): CodingKeys, driveDataPath, enableOutputToInputSync, extraArgs, idleStopMinutes, installVideoNodes, language, openMode (+4 more)

### Community 54 - "LiquidGlassContainer"
Cohesion: 0.40
Nodes (4): LiquidGlassContainer, .body, .hardwareAndPreferencesGrid, .footerActionsView

### Community 55 - "v2-macos-app/comfycolab/patches.py"
Cohesion: 0.27
Nodes (4): apply_all_patches(), patch_universal_multimedia_hook(), patch_user_manager(), patch_vhs_loadvideo()

### Community 57 - "ModelDownloadError"
Cohesion: 0.22
Nodes (8): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady

### Community 59 - "GPUType"
Cohesion: 0.20
Nodes (8): GPUType, a100, .displayName, g4, h100, .id, l4, t4

### Community 63 - "MenuBarView"
Cohesion: 0.18
Nodes (9): LiquidGlassCanvasBackdrop, .body, .body, MenuBarView, .body, .headerCard, .language, .shouldShowMetrics (+1 more)

### Community 67 - "WebViewNavigationDecision"
Cohesion: 0.33
Nodes (5): WebViewNavigationDecision, allow, cancel, download, openExternally

### Community 72 - "AppLanguage"
Cohesion: 0.13
Nodes (14): DownloadBannerState, downloading, failed, saved, AppLanguage, .displayName, en, vi (+6 more)

## Knowledge Gaps
- **388 isolated node(s):** `none`, `sendPreStopWarning`, `triggerAutoStop`, `.text`, `.isReady` (+383 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 866 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **41 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AppStringKey` connect `AppStringKey` to `Foundation`, `AppLanguage`, `URL`, `BootstrapStage`, `.text`?**
  _High betweenness centrality (0.179) - this node is a cross-community bridge._
- **Are the 28 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.heroStatusCard`) actually correct?**
  _`ColabOrchestrator` has 28 INFERRED edges - model-reasoned connections that need verification._
- **What connects `none`, `sendPreStopWarning`, `triggerAutoStop` to the rest of the system?**
  _388 weakly-connected nodes found - possible missing edges._
- **Should `json` be split into smaller, more focused modules?**
  _Cohesion score 0.07053140096618357 - nodes in this community are weakly interconnected._
- **Why does `ColabOrchestrator` connect `.establishTunnelAndBootstrap` to `MockTunnelFactory`, `PreFlightService`, `AppController`, `IdleWatchdogMonitoring`, `ModelDownloaderSheet`, `.text`, `DashboardView`, `ComfyWebViewModel`, `AppState`, `.startSteadyStateMonitoring`, `SSHCommandBuilder`, `AppSettings`, `Foundation`, `TelemetrySnapshot`, `URL`, `SettingsView`, `URL`, `LogConsoleView`, `MenuBarView`, `.stopSession`?**
  _High betweenness centrality (0.139) - this node is a cross-community bridge._
- **Should `shutil` be split into smaller, more focused modules?**
  _Cohesion score 0.09523809523809523 - nodes in this community are weakly interconnected._
- **Why does `AppLanguage` connect `AppLanguage` to `NotifyingIdleWatchdogAdapter`, `Coordinator`, `AppSettings`, `URL`, `MenuBarStatusLabel`, `BootstrapStage`, `ModelDownloadError`, `SettingsView`, `AppError`, `LogConsoleView`, `ModelDownloaderSheet`, `.text`, `DashboardView`, `ComfyWebViewModel`, `AppLanguage`, `MenuBarView`?**
  _High betweenness centrality (0.105) - this node is a cross-community bridge._