# Graph Report - ComfyColab  (2026-12-07)

## Corpus Check
- 84 files · ~110,748 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 1990 nodes · 4581 edges · 82 communities (52 shown, 30 thin omitted)
- Extraction: 91% EXTRACTED · 9% INFERRED · 0% AMBIGUOUS · INFERRED: 403 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `365ab2bc`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- Sendable
- shutil
- os
- v1-colab-notebook/tests/test_comfycolab.py
- v1-colab-notebook/comfycolab/tunnel.py
- AppStringKey
- steps
- MockTunnelFactory
- v1-colab-notebook/comfycolab/__init__.py
- PTYSessionState
- PreFlightService
- PTYProcessError
- TelemetryService
- v1-colab-notebook/comfycolab/custom_nodes.py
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
- AppDelegate
- View
- TelemetrySnapshot
- URL
- v2-macos-app/tests/test_comfycolab.py
- MenuBarStatusLabel
- TestHeadlessAndPreMountDrive
- Foundation
- SettingsView
- ComfyColabCore
- create_compact_nodes_backup
- AppError
- LogConsoleView
- CodingKeys
- LiquidGlassContainer
- WatchdogAction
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
- DownloadBannerState
- remote_bootstrap.sh
- PackageDescription
- build_app.sh
- comfycolab
- comfycolab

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
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.idleAndUptimeCard` --references--> `AppController`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.metricsCard` --references--> `AppController`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.body` --calls--> `DashboardView`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift
- `.body` --calls--> `MenuBarView`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift

## Import Cycles
- None detected.

## Communities (82 total, 30 thin omitted)

### Community 0 - "Sendable"
Cohesion: 0.17
Nodes (5): PTYHandleProtocol, PTYProcessRunner, PTYRunning, LockedCollector, .text

### Community 1 - "shutil"
Cohesion: 0.08
Nodes (19): _flatten_directory_safely(), migrate_and_flatten_storage(), build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main() (+11 more)

### Community 2 - "os"
Cohesion: 0.05
Nodes (40): load_model_subfolders(), create_compact_nodes_backup(), export_custom_nodes_manifest(), _get_git_remote_url(), _get_preferred_backup_path(), _iter_backup_files(), load_default_nodes(), restore_custom_nodes_backup() (+32 more)

### Community 4 - "v1-colab-notebook/comfycolab/tunnel.py"
Cohesion: 0.10
Nodes (13): build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), run_comfyui(), show_ssh_tailscale_card() (+5 more)

### Community 5 - "AppStringKey"
Cohesion: 0.01
Nodes (204): AppStringKey, activeSessionNotice, appName, appSubtitle, authNoURLHint, authTimeoutWarning, cancelButton, colabAuthCodePlaceholder (+196 more)

### Community 6 - "steps"
Cohesion: 0.10
Nodes (20): jobs, verify-python, python-version, version-dir, name, on, pull_request, push (+12 more)

### Community 7 - "MockTunnelFactory"
Cohesion: 0.08
Nodes (19): AsyncSessionDiscovery, ColabOrchestratorTests, InlineIdleWatchdog, InlineTelemetryMonitor, LockedRecorder, .events, .sentInputs, .spawnedCommands (+11 more)

### Community 8 - "v1-colab-notebook/comfycolab/__init__.py"
Cohesion: 0.04
Nodes (41): main(), run_doctor(), load_model_subfolders(), load_default_nodes(), setup_all_custom_nodes(), download_model_file(), load_or_save_tokens(), normalize_folder_name() (+33 more)

### Community 9 - "PTYSessionState"
Cohesion: 0.11
Nodes (3): DarwinPTYHandle, .processIdentifier, PTYSessionState

### Community 10 - "PreFlightService"
Cohesion: 0.06
Nodes (18): AppController, ComfyColabApp, .body, .preFlightCard, AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady (+10 more)

### Community 11 - "PTYProcessError"
Cohesion: 0.16
Nodes (9): OnceContinuationGate, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed, invalidUTF8Input, pipeCreationFailed (+1 more)

### Community 12 - "TelemetryService"
Cohesion: 0.08
Nodes (11): TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryService, TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload, TelemetryTaskHolder (+3 more)

### Community 13 - "v1-colab-notebook/comfycolab/custom_nodes.py"
Cohesion: 0.08
Nodes (19): _compute_requirements_stamp(), create_compact_nodes_backup(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url() (+11 more)

### Community 14 - "PTYOutputParser"
Cohesion: 0.10
Nodes (12): ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYSignal, bootstrapStage, colabAuthRequired (+4 more)

### Community 15 - "v2-macos-app/comfycolab/downloader.py"
Cohesion: 0.07
Nodes (16): main(), run_doctor(), run_download(), run_serve_headless(), run_sync_daemons_cmd(), download_model_file(), load_or_save_tokens(), normalize_folder_name() (+8 more)

### Community 16 - "v2-macos-app/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (21): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+13 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "v1-colab-notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (22): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+14 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "subprocess"
Cohesion: 0.05
Nodes (31): ensure_pixaroma_latest(), _fetch_default_head(), _get_git_head(), install_or_update_node(), _safe_print(), enable_tcmalloc(), filter_torch_requirements(), _get_gpu_compute_capability() (+23 more)

### Community 22 - "ModelDownloaderSheet"
Cohesion: 0.08
Nodes (25): LiquidGlassCanvasBackdrop, .body, LiquidGlassPalette, .body, .body, ModelDownloaderSheet, .accentColor, .batchEntryCount (+17 more)

### Community 23 - ".text"
Cohesion: 0.11
Nodes (19): AuthPromptPresentation, colabOAuth, driveMount, .id, AuthPromptSheet, .authURL, .codePlaceholder, .footerActionsView (+11 more)

### Community 24 - ".establishTunnelAndBootstrap"
Cohesion: 0.21
Nodes (3): .reattachBannerCard, ColabOrchestrator, .canForceStopRemoteRuntime

### Community 25 - "DashboardView"
Cohesion: 0.10
Nodes (15): DashboardView, .activeEmbeddedWorkspaceURL, .activeReconnectAttempt, .authPresentation, .gpuConfigurationCard, .heroStatusCard, .isSessionBusy, .isStoppingExistingSession (+7 more)

### Community 26 - "ComfyWebViewModel"
Cohesion: 0.12
Nodes (8): ComfyWebView, .body, .endpointPill, .glassToolbar, .resetZoomButton, .webSurface, ComfyWebViewModel, .zoomPercentageText

### Community 28 - "AppLanguage"
Cohesion: 0.11
Nodes (16): DashboardSection, .id, logs, overview, .symbolName, workspace, .sidebarContent, LogFilterLevel (+8 more)

### Community 30 - "AppState"
Cohesion: 0.06
Nodes (30): .accentColor, .macroStageIndex, .symbolName, AppState, bootstrapping, error, .hasRemoteRuntime, idle (+22 more)

### Community 31 - ".startSteadyStateMonitoring"
Cohesion: 0.19
Nodes (5): TaskBag, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator

### Community 34 - "Coordinator"
Cohesion: 0.15
Nodes (4): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator

### Community 35 - "SSHCommandBuilder"
Cohesion: 0.11
Nodes (6): Darwin, PortProbing, SocketPortProbe, SSHCommandBuilder, MockPortProbe, SSHCommandBuilderTests

### Community 36 - "markdown_sections.py"
Cohesion: 0.14
Nodes (8): _anchor(), _link_labels(), _main(), replace_section(), SectionCandidate, SectionDiagnostic, SectionReplacementError, validate_section_selector()

### Community 37 - "Equatable"
Cohesion: 0.19
Nodes (10): ColabSessionRecord, .name, DiscoverySource, cli, sessionsJson, DownloadMode, batch, single (+2 more)

### Community 38 - "AppSettings"
Cohesion: 0.16
Nodes (9): .isDrivePathValid, .isIdleMinutesValid, .isPortValid, .isSessionNameValid, AppSettings, .localPortProbeRange, OpenMode, embeddedWebView (+1 more)

### Community 41 - "View"
Cohesion: 0.25
Nodes (5): LiquidGlassButtonModifier, LiquidGlassCardModifier, LiquidGlassFallbackButtonStyle, LiquidGlassPillModifier, View

### Community 42 - "TelemetrySnapshot"
Cohesion: 0.13
Nodes (12): TelemetrySnapshot, .hasActiveQueueWork, .ramUsageRatio, .vramUsageRatio, .ramTotalGB, .ramTotalMB, .ramUsedGB, .ramUsedMB (+4 more)

### Community 43 - "URL"
Cohesion: 0.15
Nodes (10): BrowserOpening, ColabSessionDiscovery, CommandTimeoutError, timedOut, CommandTimeoutExecutor, LocalHealthProbing, SessionDiscovering, URLSessionHealthProbe (+2 more)

### Community 45 - "MenuBarStatusLabel"
Cohesion: 0.17
Nodes (7): MenuBarStatusLabel, .body, .compactLabel, .iconName, LiquidGlassFormatters, .idleAndUptimeCard, .metricsCard

### Community 46 - "TestHeadlessAndPreMountDrive"
Cohesion: 0.10
Nodes (3): launch_headless(), start_detached_sync_daemons(), TestHeadlessAndPreMountDrive

### Community 47 - "Foundation"
Cohesion: 0.16
Nodes (5): Foundation, ModelsAndStateTests, MockFetcherError, connectionRefused, XCTest

### Community 48 - "SettingsView"
Cohesion: 0.12
Nodes (13): .runtimePreferencesCard, .workspaceEmptyOrExternalView, SettingsView, .appAndSafetySectionCard, .body, .colabSectionCard, .disclosureCard, .footerBar (+5 more)

### Community 49 - "ComfyColabCore"
Cohesion: 0.27
Nodes (6): AppKit, Combine, ComfyColabCore, SwiftUI, UserNotifications, WebKit

### Community 50 - "create_compact_nodes_backup"
Cohesion: 0.25
Nodes (6): start_custom_nodes_backup_daemon(), _sync_worker(), start_output_to_input_sync_daemon(), _sync_worker(), _stop_existing_event(), _wait_until_node_install_stable()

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
Cohesion: 0.27
Nodes (6): LiquidGlassContainer, .body, .hardwareAndPreferencesGrid, .heroActionButtons, .actionsSection, .footerActionsView

### Community 55 - "WatchdogAction"
Cohesion: 0.50
Nodes (4): WatchdogAction, none, sendPreStopWarning, triggerAutoStop

### Community 57 - "ModelDownloadError"
Cohesion: 0.22
Nodes (8): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady

### Community 59 - "GPUType"
Cohesion: 0.18
Nodes (9): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+1 more)

### Community 63 - "MenuBarView"
Cohesion: 0.29
Nodes (5): MenuBarView, .body, .headerCard, .language, .shouldShowMetrics

### Community 67 - "WebViewNavigationDecision"
Cohesion: 0.33
Nodes (5): WebViewNavigationDecision, allow, cancel, download, openExternally

### Community 72 - "DownloadBannerState"
Cohesion: 0.50
Nodes (4): DownloadBannerState, downloading, failed, saved

## Knowledge Gaps
- **388 isolated node(s):** `overview`, `workspace`, `logs`, `.id`, `.symbolName` (+383 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 860 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **30 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AppStringKey` connect `AppStringKey` to `Sendable`, `Foundation`, `.text`, `AppLanguage`, `AppState`?**
  _High betweenness centrality (0.172) - this node is a cross-community bridge._
- **Are the 28 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.heroStatusCard`) actually correct?**
  _`ColabOrchestrator` has 28 INFERRED edges - model-reasoned connections that need verification._
- **What connects `overview`, `workspace`, `logs` to the rest of the system?**
  _388 weakly-connected nodes found - possible missing edges._
- **Should `shutil` be split into smaller, more focused modules?**
  _Cohesion score 0.08456659619450317 - nodes in this community are weakly interconnected._
- **Why does `ColabOrchestrator` connect `.establishTunnelAndBootstrap` to `Sendable`, `MockTunnelFactory`, `PTYSessionState`, `PreFlightService`, `IdleWatchdogMonitoring`, `ModelDownloaderSheet`, `.text`, `DashboardView`, `ComfyWebViewModel`, `AppState`, `.startSteadyStateMonitoring`, `SSHCommandBuilder`, `Equatable`, `AppSettings`, `AppDelegate`, `TelemetrySnapshot`, `URL`, `MenuBarStatusLabel`, `SettingsView`, `LogConsoleView`, `LiquidGlassContainer`, `GPUType`, `MenuBarView`?**
  _High betweenness centrality (0.135) - this node is a cross-community bridge._
- **Should `os` be split into smaller, more focused modules?**
  _Cohesion score 0.04677893611333868 - nodes in this community are weakly interconnected._
- **Why does `BootstrapStage` connect `AppState` to `Sendable`, `AppStringKey`, `Equatable`, `AppSettings`, `PTYOutputParser`, `.establishTunnelAndBootstrap`, `AppLanguage`?**
  _High betweenness centrality (0.100) - this node is a cross-community bridge._