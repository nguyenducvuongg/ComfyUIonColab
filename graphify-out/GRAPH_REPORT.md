# Graph Report - ComfyColab  (2026-12-07)

## Corpus Check
- 91 files · ~117,002 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 2199 nodes · 5003 edges · 106 communities (59 shown, 47 thin omitted)
- Extraction: 91% EXTRACTED · 9% INFERRED · 0% AMBIGUOUS · INFERRED: 445 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `917761d7`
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
- ComfyWebViewModel
- IdleWatchdog
- Sendable
- WebViewNavigationHelper
- AppState
- .startSteadyStateMonitoring
- NotifyingIdleWatchdogAdapter
- Coordinator
- SSHCommandBuilder
- markdown_sections.py
- Equatable
- AppLanguage
- Foundation
- View
- TelemetrySnapshot
- URL
- v2-macos-app/tests/test_comfycolab.py
- .telemetryStripBody
- TestHeadlessAndPreMountDrive
- .buildTunnelArguments
- SettingsView
- .startMonitoring
- v1-colab-notebook/comfycolab/custom_nodes.py
- AppError
- LogConsoleView
- CodingKeys
- v2-macos-app/comfycolab/tunnel.py
- PreFlightCommandResult
- ModelDownloadError
- base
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
- AccountSetupView
- PackageDescription
- build_app.sh
- comfycolab
- comfycolab
- TelemetryAndWatchdogTests
- MockTelemetryHTTPFetcher
- TestDownloaderAndCuda
- targets
- project.yml
- .refreshPreFlight
- ComfyColab
- ComfyColabCore
- MockPreFlightCommandRunner
- ComfyColabCoreTests
- AppStrings
- build_dmg.sh

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 236 edges
2. `ColabOrchestrator` - 123 edges
3. `DashboardView` - 41 edges
4. `MockTunnelFactory` - 40 edges
5. `AppController` - 38 edges
6. `TelemetrySnapshot` - 38 edges
7. `AppState` - 35 edges
8. `ModelDownloaderSheet` - 33 edges
9. `PTYOutputParser` - 33 edges
10. `ColabOrchestratorTests` - 32 edges

## Surprising Connections (you probably didn't know these)
- `.report` --references--> `AppController`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/AccountSetupView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.metricsCard` --references--> `AppController`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.body` --calls--> `DashboardView`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift
- `.body` --calls--> `MenuBarView`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift
- `.body` --calls--> `SettingsView`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/SettingsView.swift

## Import Cycles
- None detected.

## Communities (106 total, 47 thin omitted)

### Community 0 - "json"
Cohesion: 0.12
Nodes (10): main(), run_doctor(), load_default_nodes(), find_tcmalloc_path(), get_pytorch_cuda_index_url(), main(), run_doctor(), run_serve_headless() (+2 more)

### Community 1 - "shutil"
Cohesion: 0.09
Nodes (16): build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key(), _sync_remote_outputs_loop() (+8 more)

### Community 2 - "os"
Cohesion: 0.05
Nodes (39): load_model_subfolders(), create_compact_nodes_backup(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), _get_git_head(), _get_git_remote_url(), _get_preferred_backup_path() (+31 more)

### Community 4 - "v1-colab-notebook/comfycolab/tunnel.py"
Cohesion: 0.10
Nodes (14): stop_ssh_tunnel_processes(), build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), run_comfyui() (+6 more)

### Community 5 - "AppStringKey"
Cohesion: 0.01
Nodes (230): AppStringKey, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint, accountProviderLabel, accountRefreshButton (+222 more)

### Community 6 - "steps"
Cohesion: 0.10
Nodes (20): jobs, verify-python, python-version, version-dir, name, on, pull_request, push (+12 more)

### Community 7 - "MockTunnelFactory"
Cohesion: 0.06
Nodes (31): ColabAuthStatus, checking, .email, error, .isSignedIn, signedIn, signedOut, unknown (+23 more)

### Community 8 - "shutil"
Cohesion: 0.04
Nodes (35): load_model_subfolders(), create_compact_nodes_backup(), setup_all_custom_nodes(), clone_or_update_comfyui(), enable_tcmalloc(), ensure_transformers_compatibility(), filter_torch_requirements(), _get_gpu_compute_capability() (+27 more)

### Community 9 - "PTYSessionState"
Cohesion: 0.07
Nodes (15): Darwin, DarwinPTYHandle, .processIdentifier, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed (+7 more)

### Community 10 - "PreFlightService"
Cohesion: 0.17
Nodes (6): PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL, .sshDirectoryURL, PreFlightServiceTests

### Community 11 - "AppController"
Cohesion: 0.11
Nodes (7): AppController, ComfyColabApp, .body, MenuBarStatusLabel, .body, .compactLabel, .iconName

### Community 12 - "TelemetryService"
Cohesion: 0.26
Nodes (4): TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryService, URLSessionTelemetryFetcher

### Community 13 - "BootstrapStage"
Cohesion: 0.09
Nodes (22): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+14 more)

### Community 14 - "PTYOutputParser"
Cohesion: 0.11
Nodes (8): ColabSessionRecord, .name, ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYOutputParserTests

### Community 15 - "v2-macos-app/comfycolab/downloader.py"
Cohesion: 0.07
Nodes (21): download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders(), get_colab_secret() (+13 more)

### Community 16 - "v2-macos-app/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (21): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+13 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "v1-colab-notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (20): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+12 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "subprocess"
Cohesion: 0.08
Nodes (20): filter_safe_requirements(), install_custom_nodes_requirements(), clone_or_update_comfyui(), enable_tcmalloc(), ensure_transformers_compatibility(), filter_torch_requirements(), _get_gpu_compute_capability(), get_pytorch_cuda_index_url() (+12 more)

### Community 22 - "ModelDownloaderSheet"
Cohesion: 0.10
Nodes (18): ModelDownloaderSheet, .accentColor, .batchEntryCount, .credentialsAndOptionsCard, .currentRequest, .headerView, .isFilenameValid, .isFolderValid (+10 more)

### Community 23 - ".text"
Cohesion: 0.05
Nodes (45): .body, LiquidGlassPalette, .activeSessionsCard, AuthPromptPresentation, colabOAuth, driveMount, .id, AuthPromptSheet (+37 more)

### Community 24 - ".establishTunnelAndBootstrap"
Cohesion: 0.13
Nodes (4): ColabOrchestrator, .canForceStopRemoteRuntime, PTYHandleProtocol, PTYRunning

### Community 26 - "ComfyWebViewModel"
Cohesion: 0.13
Nodes (8): ComfyWebView, .body, .endpointPill, .glassToolbar, .resetZoomButton, .webSurface, ComfyWebViewModel, .zoomPercentageText

### Community 27 - "IdleWatchdog"
Cohesion: 0.16
Nodes (5): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop

### Community 28 - "Sendable"
Cohesion: 0.10
Nodes (12): ColabAuthError, .errorDescription, signOutFailed, ColabAuthService, ColabAuthServicing, KeychainTokenProbing, SecurityKeychainTokenProbe, PreFlightCommandRunning (+4 more)

### Community 30 - "AppState"
Cohesion: 0.10
Nodes (16): .accentColor, .macroStageIndex, .symbolName, AppState, bootstrapping, error, .hasRemoteRuntime, idle (+8 more)

### Community 31 - ".startSteadyStateMonitoring"
Cohesion: 0.20
Nodes (5): TaskBag, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator

### Community 34 - "Coordinator"
Cohesion: 0.14
Nodes (4): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator

### Community 36 - "markdown_sections.py"
Cohesion: 0.14
Nodes (8): _anchor(), _link_labels(), _main(), replace_section(), SectionCandidate, SectionDiagnostic, SectionReplacementError, validate_section_selector()

### Community 37 - "Equatable"
Cohesion: 0.22
Nodes (8): DiscoverySource, cli, sessionsJson, DownloadMode, batch, single, ModelDownloadRequest, .isValid

### Community 38 - "AppLanguage"
Cohesion: 0.08
Nodes (24): DashboardSection, account, .id, logs, overview, .symbolName, workspace, .sidebarContent (+16 more)

### Community 39 - "Foundation"
Cohesion: 0.07
Nodes (13): AppKit, Combine, ComfyColabCore, Foundation, SwiftUI, UserNotifications, AppDelegate, AppNotificationDispatcher (+5 more)

### Community 41 - "View"
Cohesion: 0.16
Nodes (10): ElevatedCardModifier, LiquidGlassButtonModifier, LiquidGlassCardModifier, LiquidGlassChromeModifier, LiquidGlassContainer, .body, LiquidGlassFallbackButtonStyle, LiquidGlassPillModifier (+2 more)

### Community 42 - "TelemetrySnapshot"
Cohesion: 0.13
Nodes (12): TelemetrySnapshot, .hasActiveQueueWork, .ramUsageRatio, .vramUsageRatio, .ramTotalGB, .ramTotalMB, .ramUsedGB, .ramUsedMB (+4 more)

### Community 43 - "URL"
Cohesion: 0.12
Nodes (10): BrowserOpening, ColabSessionDiscovery, CommandTimeoutError, timedOut, CommandTimeoutExecutor, LocalHealthProbing, OnceContinuationGate, SessionDiscovering (+2 more)

### Community 45 - ".telemetryStripBody"
Cohesion: 0.14
Nodes (5): GPUType, .vramSpecBadge, LiquidGlassFormatters, .telemetryStripCard, .metricsCard

### Community 47 - ".buildTunnelArguments"
Cohesion: 0.22
Nodes (3): PortProbing, SocketPortProbe, MockPortProbe

### Community 48 - "SettingsView"
Cohesion: 0.12
Nodes (15): .languageSwitchPill, .runtimePreferencesCard, SettingsView, .appAndSafetySectionCard, .body, .colabSectionCard, .disclosureCard, .footerBar (+7 more)

### Community 50 - "v1-colab-notebook/comfycolab/custom_nodes.py"
Cohesion: 0.08
Nodes (17): _compute_requirements_stamp(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url(), _get_preferred_backup_path() (+9 more)

### Community 51 - "AppError"
Cohesion: 0.14
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 52 - "LogConsoleView"
Cohesion: 0.21
Nodes (6): LogConsoleView, .body, .filteredEntries, .language, .logBodyContainer, .toolbarHeader

### Community 53 - "CodingKeys"
Cohesion: 0.15
Nodes (12): CodingKeys, driveDataPath, enableOutputToInputSync, extraArgs, idleStopMinutes, installVideoNodes, language, openMode (+4 more)

### Community 54 - "v2-macos-app/comfycolab/tunnel.py"
Cohesion: 0.10
Nodes (15): build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), _launch_detached_server(), run_comfyui() (+7 more)

### Community 55 - "PreFlightCommandResult"
Cohesion: 0.16
Nodes (4): AsyncPipeReader, PreFlightCommandResult, ProcessEnvironmentBuilder, SystemPreFlightCommandRunner

### Community 57 - "ModelDownloadError"
Cohesion: 0.22
Nodes (8): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady

### Community 58 - "base"
Cohesion: 0.11
Nodes (18): ASSETCATALOG_COMPILER_APPICON_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME, GENERATE_INFOPLIST_FILE (+10 more)

### Community 59 - "GPUType"
Cohesion: 0.17
Nodes (9): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+1 more)

### Community 63 - "MenuBarView"
Cohesion: 0.18
Nodes (9): LiquidGlassCanvasBackdrop, .body, .detailSurface, MenuBarView, .body, .headerCard, .language, .shouldShowMetrics (+1 more)

### Community 67 - "WebViewNavigationDecision"
Cohesion: 0.33
Nodes (5): WebViewNavigationDecision, allow, cancel, download, openExternally

### Community 72 - "DownloadBannerState"
Cohesion: 0.50
Nodes (4): DownloadBannerState, downloading, failed, saved

### Community 74 - "AccountSetupView"
Cohesion: 0.18
Nodes (8): AccountSetupView, .authDetailBody, .authStatusBadge, .authTintColor, .body, .isBusyWithRuntime, .language, .report

### Community 81 - "TelemetryAndWatchdogTests"
Cohesion: 0.18
Nodes (5): TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload, TelemetryAndWatchdogTests

### Community 84 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 91 - "project.yml"
Cohesion: 0.22
Nodes (8): macOS, name, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, settings, targets

### Community 93 - "ComfyColab"
Cohesion: 0.25
Nodes (8): dependencies, platform, settings, sources, type, embed, excludes, ComfyColab

### Community 94 - "ComfyColabCore"
Cohesion: 0.29
Nodes (7): platform, settings, sources, type, sources, path, ComfyColabCore

### Community 95 - "MockPreFlightCommandRunner"
Cohesion: 0.38
Nodes (3): MockPreFlightCommandRunner, .invocations, RecordedInvocation

### Community 96 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

## Knowledge Gaps
- **430 isolated node(s):** `UserNotifications`, `overview`, `workspace`, `account`, `logs` (+425 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 956 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **47 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AppStringKey` connect `AppStringKey` to `AppStrings`, `AppLanguage`, `BootstrapStage`, `.text`, `Sendable`?**
  _High betweenness centrality (0.176) - this node is a cross-community bridge._
- **Are the 35 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 35 INFERRED edges - model-reasoned connections that need verification._
- **What connects `UserNotifications`, `overview`, `workspace` to the rest of the system?**
  _430 weakly-connected nodes found - possible missing edges._
- **Should `json` be split into smaller, more focused modules?**
  _Cohesion score 0.12 - nodes in this community are weakly interconnected._
- **Why does `ColabOrchestrator` connect `.establishTunnelAndBootstrap` to `MockTunnelFactory`, `PreFlightService`, `AppController`, `BootstrapStage`, `PTYOutputParser`, `IdleWatchdogMonitoring`, `ModelDownloaderSheet`, `.text`, `Sendable`, `AppState`, `.startSteadyStateMonitoring`, `AppLanguage`, `Foundation`, `TelemetrySnapshot`, `URL`, `.buildTunnelArguments`, `SettingsView`, `LogConsoleView`, `GPUType`, `MenuBarView`, `AccountSetupView`, `.refreshPreFlight`?**
  _High betweenness centrality (0.106) - this node is a cross-community bridge._
- **Should `shutil` be split into smaller, more focused modules?**
  _Cohesion score 0.09411764705882353 - nodes in this community are weakly interconnected._
- **Why does `BootstrapStage` connect `BootstrapStage` to `AppStringKey`, `AppLanguage`, `Equatable`, `.establishTunnelAndBootstrap`, `Sendable`, `AppState`?**
  _High betweenness centrality (0.102) - this node is a cross-community bridge._