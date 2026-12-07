# Graph Report - ComfyColab  (2026-12-07)

## Corpus Check
- 93 files · ~123,084 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 2526 nodes · 5471 edges · 299 communities (55 shown, 244 thin omitted)
- Extraction: 91% EXTRACTED · 9% INFERRED · 0% AMBIGUOUS · INFERRED: 517 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `04636d1b`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- ComfyColab_App/scripts/local_connect.py
- subprocess
- ComfyColab_App/tests/test_comfycolab.py
- ComfyColab_App/comfycolab/tunnel.py
- AppStringKey
- steps
- os
- PreFlightService
- AppController
- PTYOutputParser
- ComfyColab_App/comfycolab/__init__.py
- comfyColab_Notebook/comfycolab/ssh_tunnel.py
- common.sh
- MockTunnelFactory
- steps
- ComfyColab_App/comfycolab/sync_daemon.py
- .text
- ColabOrchestrator
- ComfyWebViewModel
- XCTestCase
- Coordinator
- markdown_sections.py
- Equatable
- AppLanguage
- Foundation
- View
- comfyColab_Notebook/tests/test_comfycolab.py
- .stripANSI
- shutil
- PTYSessionState
- ModelDownloaderSheet
- IdleWatchdog
- ComfyColab_App/comfycolab/cli.py
- AuthPromptSheet
- .telemetryStripBody
- SSHCommandBuilder
- TestHeadlessAndPreMountDrive
- AppState
- .buildTunnelArguments
- ModelDownloadRequest
- TelemetrySnapshot
- base
- SettingsView
- Package.swift
- MockTelemetryHTTPFetcher
- GPUType
- ComfyWebView
- WebViewNavigationHelper
- TelemetryService
- AppError
- PTYSignal
- CodingKeys
- NotifyingIdleWatchdogAdapter
- AccountSetupView
- LogConsoleView
- TelemetryServiceError
- WebViewNavigationDecision
- comfyColab_Notebook/comfycolab/sync_daemon.py
- targets
- ModelDownloadError
- project.yml
- ComfyColab
- TestSSHTailscaleAndLocalConnect
- TestSSHTailscaleAndLocalConnect
- ComfyColabCore
- TelemetryTaskHolder
- TestRequirementFiltersPixaromaAndBackup
- TestRequirementFiltersPixaromaAndBackup
- ComfyColabCoreTests
- TestConfigAndNotebooks
- TestDownloaderAndCuda
- TestStorageAndSymlinks
- TestConfigAndNotebooks
- TestStorageAndSymlinks
- AppStrings
- remote_bootstrap.sh
- TestDownloaderAndCuda
- build_dmg.sh
- build_app.sh
- comfycolab
- comfycolab

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 253 edges
2. `ColabOrchestrator` - 138 edges
3. `DashboardView` - 45 edges
4. `MockTunnelFactory` - 44 edges
5. `AppController` - 38 edges
6. `TelemetrySnapshot` - 38 edges
7. `ColabOrchestratorTests` - 36 edges
8. `AppState` - 35 edges
9. `ModelDownloaderSheet` - 33 edges
10. `PTYOutputParser` - 33 edges

## Surprising Connections (you probably didn't know these)
- `.report` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/AccountSetupView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.metricsCard` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.body` --calls--> `DashboardView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift
- `.body` --calls--> `SettingsView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/SettingsView.swift
- `.body` --references--> `ColabOrchestrator`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Services/ColabOrchestrator.swift

## Import Cycles
- None detected.

## Communities (299 total, 244 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.09
Nodes (14): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting, KeychainColabAccountVault (+6 more)

### Community 1 - "ComfyColab_App/scripts/local_connect.py"
Cohesion: 0.10
Nodes (16): build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key(), _sync_remote_outputs_loop() (+8 more)

### Community 2 - "subprocess"
Cohesion: 0.04
Nodes (39): main(), run_doctor(), load_model_subfolders(), clone_or_update_comfyui(), enable_tcmalloc(), ensure_transformers_compatibility(), filter_torch_requirements(), find_tcmalloc_path() (+31 more)

### Community 4 - "ComfyColab_App/comfycolab/tunnel.py"
Cohesion: 0.04
Nodes (40): get_colab_secret(), mount_google_drive(), _prepare_drive_data_dir(), setup_timezone(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command() (+32 more)

### Community 5 - "AppStringKey"
Cohesion: 0.01
Nodes (247): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+239 more)

### Community 6 - "steps"
Cohesion: 0.10
Nodes (20): jobs, verify-python, python-version, version-dir, name, on, pull_request, push (+12 more)

### Community 8 - "os"
Cohesion: 0.06
Nodes (25): load_model_subfolders(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), _get_git_head(), _get_git_remote_url(), install_or_update_node(), _iter_backup_files() (+17 more)

### Community 10 - "PreFlightService"
Cohesion: 0.07
Nodes (16): .preFlightCard, AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL (+8 more)

### Community 11 - "AppController"
Cohesion: 0.10
Nodes (7): AppController, ComfyColabApp, .body, .detailSurface, MenuBarView, .language, .shouldShowMetrics

### Community 15 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.06
Nodes (22): download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders(), enable_tcmalloc() (+14 more)

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (21): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+13 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "MockTunnelFactory"
Cohesion: 0.05
Nodes (28): AsyncSessionDiscovery, ColabOrchestratorTests, CountingSessionDiscovery, .discoverCallCount, InlineIdleWatchdog, InlineTelemetryMonitor, LockedRecorder, .events (+20 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "ComfyColab_App/comfycolab/sync_daemon.py"
Cohesion: 0.09
Nodes (18): _get_preferred_backup_path(), restore_custom_nodes_backup(), _safe_extract_tar_stream(), clone_or_update_comfyui(), ensure_transformers_compatibility(), launch_setup(), _is_pid_alive(), _read_pid_file() (+10 more)

### Community 23 - ".text"
Cohesion: 0.09
Nodes (27): DashboardView, .accountQuickSwitcherMenuContent, .activeReconnectAttempt, .canShowTelemetry, .gpuConfigurationCard, .hardwareAndPreferencesGrid, .heroBannerCard, .heroPrimaryActionColumn (+19 more)

### Community 24 - "ColabOrchestrator"
Cohesion: 0.05
Nodes (26): .activeSessionsCard, .googleAccountCard, .footerActionsView, .body, ColabSessionRecord, .name, BrowserOpening, ColabOrchestrator (+18 more)

### Community 34 - "Coordinator"
Cohesion: 0.15
Nodes (4): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator

### Community 36 - "markdown_sections.py"
Cohesion: 0.14
Nodes (8): _anchor(), _link_labels(), _main(), replace_section(), SectionCandidate, SectionDiagnostic, SectionReplacementError, validate_section_selector()

### Community 37 - "Equatable"
Cohesion: 0.10
Nodes (18): DownloadBannerState, downloading, failed, saved, BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK (+10 more)

### Community 38 - "AppLanguage"
Cohesion: 0.07
Nodes (24): DashboardSection, account, .id, logs, overview, .symbolName, workspace, .sidebarContent (+16 more)

### Community 39 - "Foundation"
Cohesion: 0.08
Nodes (12): AppKit, Combine, AppDelegate, AppNotificationDispatcher, MockFetcherError, connectionRefused, ComfyColabCore, Foundation (+4 more)

### Community 41 - "View"
Cohesion: 0.14
Nodes (13): BrandAvatarIconView, .body, ElevatedCardModifier, LiquidGlassButtonModifier, LiquidGlassCardModifier, LiquidGlassChromeModifier, LiquidGlassContainer, .body (+5 more)

### Community 46 - ".stripANSI"
Cohesion: 0.06
Nodes (24): ColabAuthError, .errorDescription, signOutFailed, ColabAuthService, ColabAuthServicing, ColabAuthStatus, checking, .email (+16 more)

### Community 50 - "shutil"
Cohesion: 0.06
Nodes (28): _compute_requirements_stamp(), create_compact_nodes_backup(), filter_safe_requirements(), install_custom_nodes_requirements(), _supports_zstd(), _compute_requirements_stamp(), create_compact_nodes_backup(), ensure_pixaroma_latest() (+20 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.07
Nodes (15): DarwinPTYHandle, .processIdentifier, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed, invalidUTF8Input (+7 more)

### Community 58 - "ModelDownloaderSheet"
Cohesion: 0.07
Nodes (26): LiquidGlassCanvasBackdrop, .body, LiquidGlassPalette, .body, .body, ModelDownloaderSheet, .accentColor, .batchEntryCount (+18 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.15
Nodes (5): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop

### Community 61 - "ComfyColab_App/comfycolab/cli.py"
Cohesion: 0.09
Nodes (13): main(), run_doctor(), run_download(), run_serve_headless(), run_sync_daemons_cmd(), filter_torch_requirements(), find_tcmalloc_path(), _get_gpu_compute_capability() (+5 more)

### Community 62 - "AuthPromptSheet"
Cohesion: 0.10
Nodes (17): AuthPromptPresentation, colabOAuth, driveMount, .id, AuthPromptSheet, .authURL, .codePlaceholder, .headerView (+9 more)

### Community 64 - ".telemetryStripBody"
Cohesion: 0.13
Nodes (10): MenuBarStatusLabel, .body, .compactLabel, .iconName, LiquidGlassFormatters, .authDetailBody, .savedAccountsCard, .computeUnitsTile (+2 more)

### Community 67 - "AppState"
Cohesion: 0.10
Nodes (16): .accentColor, .macroStageIndex, .symbolName, AppState, bootstrapping, error, .hasRemoteRuntime, idle (+8 more)

### Community 68 - ".buildTunnelArguments"
Cohesion: 0.18
Nodes (3): PortProbing, SocketPortProbe, MockPortProbe

### Community 69 - "ModelDownloadRequest"
Cohesion: 0.22
Nodes (8): DiscoverySource, cli, sessionsJson, DownloadMode, batch, single, ModelDownloadRequest, .isValid

### Community 71 - "TelemetrySnapshot"
Cohesion: 0.13
Nodes (12): TelemetrySnapshot, .hasActiveQueueWork, .ramUsageRatio, .vramUsageRatio, .ramTotalGB, .ramTotalMB, .ramUsedGB, .ramUsedMB (+4 more)

### Community 72 - "base"
Cohesion: 0.11
Nodes (18): ASSETCATALOG_COMPILER_APPICON_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME, GENERATE_INFOPLIST_FILE (+10 more)

### Community 73 - "SettingsView"
Cohesion: 0.15
Nodes (12): SettingsView, .appAndSafetySectionCard, .body, .colabSectionCard, .disclosureCard, .isFormValid, .isIdleMinutesValid, .isPortValid (+4 more)

### Community 76 - "MockTelemetryHTTPFetcher"
Cohesion: 0.18
Nodes (3): MockTelemetryHTTPFetcher, .requestedURLs, TelemetryAndWatchdogTests

### Community 77 - "GPUType"
Cohesion: 0.17
Nodes (10): .vramSpecBadge, GPUConfig, GPUType, a100, .displayName, g4, h100, .id (+2 more)

### Community 78 - "ComfyWebView"
Cohesion: 0.15
Nodes (6): ComfyWebView, .body, .endpointPill, .glassToolbar, .resetZoomButton, .webSurface

### Community 80 - "TelemetryService"
Cohesion: 0.26
Nodes (4): TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryService, URLSessionTelemetryFetcher

### Community 83 - "AppError"
Cohesion: 0.14
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 84 - "PTYSignal"
Cohesion: 0.18
Nodes (10): ParsePhase, bootstrapping, driveMount, provisioning, PTYSignal, bootstrapStage, colabAuthRequired, driveAuthPropagated (+2 more)

### Community 91 - "CodingKeys"
Cohesion: 0.15
Nodes (12): CodingKeys, driveDataPath, enableOutputToInputSync, extraArgs, idleStopMinutes, installVideoNodes, language, openMode (+4 more)

### Community 93 - "AccountSetupView"
Cohesion: 0.18
Nodes (7): AccountSetupView, .authStatusBadge, .authTintColor, .body, .isBusyWithRuntime, .language, .report

### Community 94 - "LogConsoleView"
Cohesion: 0.21
Nodes (6): LogConsoleView, .body, .filteredEntries, .language, .logBodyContainer, .toolbarHeader

### Community 95 - "TelemetryServiceError"
Cohesion: 0.18
Nodes (4): TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload

### Community 96 - "WebViewNavigationDecision"
Cohesion: 0.20
Nodes (6): WebViewNavigationDecision, allow, cancel, download, openExternally, WebViewPolicyTests

### Community 98 - "comfyColab_Notebook/comfycolab/sync_daemon.py"
Cohesion: 0.25
Nodes (6): start_custom_nodes_backup_daemon(), _sync_worker(), start_output_to_input_sync_daemon(), _sync_worker(), _stop_existing_event(), _wait_until_node_install_stable()

### Community 99 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 100 - "ModelDownloadError"
Cohesion: 0.22
Nodes (8): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady

### Community 106 - "project.yml"
Cohesion: 0.22
Nodes (8): macOS, name, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, settings, targets

### Community 107 - "ComfyColab"
Cohesion: 0.25
Nodes (8): dependencies, platform, settings, sources, type, embed, excludes, ComfyColab

### Community 110 - "ComfyColabCore"
Cohesion: 0.29
Nodes (7): platform, settings, sources, type, sources, path, ComfyColabCore

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

## Knowledge Gaps
- **461 isolated node(s):** `PackageDescription`, `UserNotifications`, `overview`, `workspace`, `account` (+456 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 1183 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **244 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AppStringKey` connect `AppStringKey` to `Equatable`, `AppLanguage`, `.text`, `AppStrings`, `ColabOrchestrator`?**
  _High betweenness centrality (0.191) - this node is a cross-community bridge._
- **Are the 39 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 39 INFERRED edges - model-reasoned connections that need verification._
- **What connects `PackageDescription`, `UserNotifications`, `overview` to the rest of the system?**
  _461 weakly-connected nodes found - possible missing edges._
- **Should `SavedColabAccount` be split into smaller, more focused modules?**
  _Cohesion score 0.08708357685563997 - nodes in this community are weakly interconnected._
- **Why does `ColabOrchestrator` connect `ColabOrchestrator` to `SavedColabAccount`, `PreFlightService`, `AppController`, `MockTunnelFactory`, `.text`, `ComfyWebViewModel`, `AppLanguage`, `Foundation`, `View`, `.stripANSI`, `ModelDownloaderSheet`, `AuthPromptSheet`, `.telemetryStripBody`, `SSHCommandBuilder`, `AppState`, `.buildTunnelArguments`, `TelemetrySnapshot`, `SettingsView`, `GPUType`, `AccountSetupView`, `LogConsoleView`?**
  _High betweenness centrality (0.090) - this node is a cross-community bridge._
- **Should `ComfyColab_App/scripts/local_connect.py` be split into smaller, more focused modules?**
  _Cohesion score 0.0960960960960961 - nodes in this community are weakly interconnected._
- **Why does `BootstrapStage` connect `Equatable` to `AppState`, `AppStringKey`, `ModelDownloadRequest`, `AppLanguage`, `PTYSignal`, `ColabOrchestrator`?**
  _High betweenness centrality (0.084) - this node is a cross-community bridge._