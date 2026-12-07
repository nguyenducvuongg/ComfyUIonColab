# Graph Report - ComfyColab  (2026-12-07)

## Corpus Check
- 93 files · ~123,005 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 2335 nodes · 5467 edges · 102 communities (57 shown, 45 thin omitted)
- Extraction: 91% EXTRACTED · 9% INFERRED · 0% AMBIGUOUS · INFERRED: 515 edges (avg confidence: 0.85)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `460ed48d`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- shutil
- subprocess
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
- v2-macos-app/comfycolab/sync_daemon.py
- .establishTunnelAndBootstrap
- ModelDownloaderSheet
- .text
- .establishTunnelAndBootstrap
- ComfyWebViewModel
- IdleWatchdog
- Sendable
- WebViewNavigationHelper
- AppError
- .startSteadyStateMonitoring
- AppDelegate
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
- Error
- .buildTunnelArguments
- SettingsView
- v1-colab-notebook/comfycolab/__init__.py
- LogConsoleView
- v2-macos-app/comfycolab/tunnel.py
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
- ComfyColab
- ComfyColabCore
- ComfyColabCoreTests
- AppStrings
- build_dmg.sh

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 253 edges
2. `ColabOrchestrator` - 138 edges
3. `DashboardView` - 45 edges
4. `MockTunnelFactory` - 44 edges
5. `AppController` - 38 edges
6. `TelemetrySnapshot` - 38 edges
7. `ColabOrchestratorTests` - 36 edges
8. `PTYOutputParser` - 33 edges
9. `ModelDownloaderSheet` - 33 edges
10. `AppLanguage` - 32 edges

## Surprising Connections (you probably didn't know these)
- `.report` --references--> `AppController`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/AccountSetupView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/AuthPromptSheet.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/ModelDownloaderSheet.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Views/SettingsView.swift → v2-macos-app/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift

## Import Cycles
- None detected.

## Communities (102 total, 45 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.08
Nodes (14): CryptoKit, ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting (+6 more)

### Community 1 - "shutil"
Cohesion: 0.07
Nodes (23): build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key(), _sync_remote_outputs_loop() (+15 more)

### Community 2 - "subprocess"
Cohesion: 0.04
Nodes (40): load_model_subfolders(), _compute_requirements_stamp(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url() (+32 more)

### Community 4 - "v1-colab-notebook/comfycolab/tunnel.py"
Cohesion: 0.10
Nodes (13): build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), run_comfyui(), show_ssh_tailscale_card() (+5 more)

### Community 5 - "AppStringKey"
Cohesion: 0.01
Nodes (247): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+239 more)

### Community 6 - "steps"
Cohesion: 0.10
Nodes (20): jobs, verify-python, python-version, version-dir, name, on, pull_request, push (+12 more)

### Community 7 - "MockTunnelFactory"
Cohesion: 0.05
Nodes (28): AsyncSessionDiscovery, ColabOrchestratorTests, CountingSessionDiscovery, .discoverCallCount, InlineIdleWatchdog, InlineTelemetryMonitor, LockedRecorder, .events (+20 more)

### Community 8 - "shutil"
Cohesion: 0.06
Nodes (23): main(), run_doctor(), load_model_subfolders(), enable_tcmalloc(), filter_torch_requirements(), find_tcmalloc_path(), _get_gpu_compute_capability(), get_pytorch_cuda_index_url() (+15 more)

### Community 9 - "PTYSessionState"
Cohesion: 0.07
Nodes (14): DarwinPTYHandle, .processIdentifier, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed, invalidUTF8Input (+6 more)

### Community 10 - "PreFlightService"
Cohesion: 0.08
Nodes (15): AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL (+7 more)

### Community 11 - "AppController"
Cohesion: 0.11
Nodes (4): AppController, ComfyColabApp, .body, NotifyingIdleWatchdogAdapter

### Community 12 - "TelemetryService"
Cohesion: 0.18
Nodes (4): TelemetryHTTPFetching, TelemetryService, TelemetryTaskHolder, URLSessionTelemetryFetcher

### Community 13 - "BootstrapStage"
Cohesion: 0.11
Nodes (17): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+9 more)

### Community 14 - "PTYOutputParser"
Cohesion: 0.13
Nodes (6): ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYOutputParserTests

### Community 15 - "v2-macos-app/comfycolab/downloader.py"
Cohesion: 0.08
Nodes (17): download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders(), run_downloader_ui() (+9 more)

### Community 16 - "v2-macos-app/comfycolab/ssh_tunnel.py"
Cohesion: 0.08
Nodes (22): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+14 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "v1-colab-notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (22): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+14 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "v2-macos-app/comfycolab/sync_daemon.py"
Cohesion: 0.09
Nodes (18): create_compact_nodes_backup(), _get_preferred_backup_path(), _iter_backup_files(), restore_custom_nodes_backup(), _safe_extract_tar_stream(), _supports_zstd(), _is_pid_alive(), _read_pid_file() (+10 more)

### Community 22 - "ModelDownloaderSheet"
Cohesion: 0.10
Nodes (18): ModelDownloaderSheet, .accentColor, .batchEntryCount, .credentialsAndOptionsCard, .currentRequest, .headerView, .isFilenameValid, .isFolderValid (+10 more)

### Community 23 - ".text"
Cohesion: 0.05
Nodes (43): LiquidGlassPalette, AuthPromptPresentation, colabOAuth, driveMount, .id, AuthPromptSheet, .authURL, .codePlaceholder (+35 more)

### Community 24 - ".establishTunnelAndBootstrap"
Cohesion: 0.11
Nodes (4): ColabOrchestrator, .canForceStopRemoteRuntime, IdleWatchdogMonitoring, TelemetryMonitoring

### Community 26 - "ComfyWebViewModel"
Cohesion: 0.12
Nodes (8): ComfyWebView, .body, .endpointPill, .glassToolbar, .resetZoomButton, .webSurface, ComfyWebViewModel, .zoomPercentageText

### Community 27 - "IdleWatchdog"
Cohesion: 0.11
Nodes (6): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop, TelemetryAndWatchdogTests

### Community 28 - "Sendable"
Cohesion: 0.08
Nodes (19): ColabAuthService, ColabAuthServicing, ColabAuthStatus, checking, .email, error, .isSignedIn, signedIn (+11 more)

### Community 30 - "AppError"
Cohesion: 0.06
Nodes (28): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+20 more)

### Community 31 - ".startSteadyStateMonitoring"
Cohesion: 0.21
Nodes (5): TaskBag, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator

### Community 34 - "Coordinator"
Cohesion: 0.14
Nodes (4): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator

### Community 35 - "SSHCommandBuilder"
Cohesion: 0.17
Nodes (3): .footerActionsView, SSHCommandBuilder, SSHCommandBuilderTests

### Community 36 - "markdown_sections.py"
Cohesion: 0.14
Nodes (8): _anchor(), _link_labels(), _main(), replace_section(), SectionCandidate, SectionDiagnostic, SectionReplacementError, validate_section_selector()

### Community 37 - "Equatable"
Cohesion: 0.19
Nodes (10): ColabSessionRecord, .name, DiscoverySource, cli, sessionsJson, DownloadMode, batch, single (+2 more)

### Community 38 - "AppLanguage"
Cohesion: 0.06
Nodes (36): DashboardSection, account, .id, logs, overview, .symbolName, workspace, .sidebarContent (+28 more)

### Community 39 - "Foundation"
Cohesion: 0.11
Nodes (12): AppKit, Combine, ComfyColabCore, Darwin, Foundation, SwiftUI, UserNotifications, ModelsAndStateTests (+4 more)

### Community 41 - "View"
Cohesion: 0.13
Nodes (13): BrandAvatarIconView, .body, ElevatedCardModifier, LiquidGlassButtonModifier, LiquidGlassCardModifier, LiquidGlassChromeModifier, LiquidGlassContainer, .body (+5 more)

### Community 42 - "TelemetrySnapshot"
Cohesion: 0.13
Nodes (12): TelemetrySnapshot, .hasActiveQueueWork, .ramUsageRatio, .vramUsageRatio, .ramTotalGB, .ramTotalMB, .ramUsedGB, .ramUsedMB (+4 more)

### Community 43 - "URL"
Cohesion: 0.15
Nodes (10): BrowserOpening, ColabSessionDiscovery, CommandTimeoutError, timedOut, CommandTimeoutExecutor, LocalHealthProbing, SessionDiscovering, URLSessionHealthProbe (+2 more)

### Community 45 - ".telemetryStripBody"
Cohesion: 0.09
Nodes (14): MenuBarStatusLabel, .body, .compactLabel, .iconName, AppState, .accentColor, .macroStageIndex, .symbolName (+6 more)

### Community 47 - ".buildTunnelArguments"
Cohesion: 0.22
Nodes (3): PortProbing, SocketPortProbe, MockPortProbe

### Community 48 - "SettingsView"
Cohesion: 0.12
Nodes (15): .languageSwitchPill, .runtimePreferencesCard, SettingsView, .appAndSafetySectionCard, .body, .colabSectionCard, .disclosureCard, .footerBar (+7 more)

### Community 50 - "v1-colab-notebook/comfycolab/__init__.py"
Cohesion: 0.05
Nodes (34): _compute_requirements_stamp(), create_compact_nodes_backup(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url() (+26 more)

### Community 52 - "LogConsoleView"
Cohesion: 0.21
Nodes (6): LogConsoleView, .body, .filteredEntries, .language, .logBodyContainer, .toolbarHeader

### Community 54 - "v2-macos-app/comfycolab/tunnel.py"
Cohesion: 0.05
Nodes (18): launch_headless(), start_comfyui_and_tunnel(), build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes() (+10 more)

### Community 57 - "ModelDownloadError"
Cohesion: 0.15
Nodes (11): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady (+3 more)

### Community 58 - "base"
Cohesion: 0.11
Nodes (18): ASSETCATALOG_COMPILER_APPICON_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME, GENERATE_INFOPLIST_FILE (+10 more)

### Community 59 - "GPUType"
Cohesion: 0.17
Nodes (9): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+1 more)

### Community 63 - "MenuBarView"
Cohesion: 0.18
Nodes (9): LiquidGlassCanvasBackdrop, .body, .body, .detailSurface, MenuBarView, .body, .language, .shouldShowMetrics (+1 more)

### Community 67 - "WebViewNavigationDecision"
Cohesion: 0.33
Nodes (5): WebViewNavigationDecision, allow, cancel, download, openExternally

### Community 72 - "DownloadBannerState"
Cohesion: 0.50
Nodes (4): DownloadBannerState, downloading, failed, saved

### Community 74 - "AccountSetupView"
Cohesion: 0.10
Nodes (14): AccountSetupView, .activeSessionsCard, .authDetailBody, .authStatusBadge, .authTintColor, .body, .googleAccountCard, .isBusyWithRuntime (+6 more)

### Community 81 - "TelemetryAndWatchdogTests"
Cohesion: 0.18
Nodes (4): TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload

### Community 82 - "MockTelemetryHTTPFetcher"
Cohesion: 0.21
Nodes (3): TelemetryHTTPResponse, MockTelemetryHTTPFetcher, .requestedURLs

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

### Community 96 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

## Knowledge Gaps
- **461 isolated node(s):** `.accentColor`, `.symbolName`, `.macroStageIndex`, `.body`, `.vramSpecBadge` (+456 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 991 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **45 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AppStringKey` connect `AppStringKey` to `AppStrings`, `AppLanguage`, `BootstrapStage`, `MockTelemetryHTTPFetcher`, `.text`?**
  _High betweenness centrality (0.185) - this node is a cross-community bridge._
- **Are the 39 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 39 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.accentColor`, `.symbolName`, `.macroStageIndex` to the rest of the system?**
  _461 weakly-connected nodes found - possible missing edges._
- **Should `SavedColabAccount` be split into smaller, more focused modules?**
  _Cohesion score 0.08416130917592052 - nodes in this community are weakly interconnected._
- **Why does `AppLanguage` connect `AppLanguage` to `Coordinator`, `Equatable`, `Foundation`, `AccountSetupView`, `AppController`, `.telemetryStripBody`, `SettingsView`, `MockTelemetryHTTPFetcher`, `LogConsoleView`, `ModelDownloaderSheet`, `.text`, `ModelDownloadError`, `ComfyWebViewModel`, `IdleWatchdog`, `MenuBarView`?**
  _High betweenness centrality (0.101) - this node is a cross-community bridge._
- **Should `shutil` be split into smaller, more focused modules?**
  _Cohesion score 0.06748911465892599 - nodes in this community are weakly interconnected._
- **Why does `ColabOrchestrator` connect `.establishTunnelAndBootstrap` to `SavedColabAccount`, `MockTunnelFactory`, `PreFlightService`, `AppController`, `.establishTunnelAndBootstrap`, `ModelDownloaderSheet`, `.text`, `ComfyWebViewModel`, `Sendable`, `.startSteadyStateMonitoring`, `AppDelegate`, `SSHCommandBuilder`, `Equatable`, `AppLanguage`, `View`, `TelemetrySnapshot`, `URL`, `.telemetryStripBody`, `.buildTunnelArguments`, `SettingsView`, `LogConsoleView`, `GPUType`, `MenuBarView`, `AccountSetupView`?**
  _High betweenness centrality (0.096) - this node is a cross-community bridge._