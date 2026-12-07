# Graph Report - ComfyColab  (2026-12-07)

## Corpus Check
- 138 files · ~138,941 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 3470 nodes · 7410 edges · 365 communities (95 shown, 270 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 844 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `b740edf4`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- ComfyColab_App/scripts/local_connect.py
- json
- ComfyColab_App/tests/test_comfycolab.py
- ComfyColab_App/comfycolab/ssh_tunnel.py
- AppStringKey
- steps
- subprocess
- PreFlightService
- AppController
- PTYOutputParser
- ComfyColab_App/comfycolab/__init__.py
- comfyColab_Notebook/comfycolab/ssh_tunnel.py
- common.sh
- MockTunnelFactory
- steps
- ComfyColab_App/comfycolab/sync_daemon.py
- DashboardView
- .init
- AppLanguage
- Error
- FLXEmptyStyle.swift
- WebViewNavigationHelper
- markdown_sections.py
- Coordinator
- AppSettings
- AppDelegate
- View
- comfyColab_Notebook/tests/test_comfycolab.py
- FLXFormFieldStyle.swift
- ColabAuthService
- FLXButton
- shutil
- PTYSessionState
- ModelDownloaderSheet
- IdleWatchdog
- StubAuthCommandRunner
- AuthPromptSheet
- Equatable
- SSHCommandBuilder
- TestHeadlessAndPreMountDrive
- AppState
- .buildTunnelArguments
- ColabSessionRecord
- TelemetrySnapshot
- base
- SettingsView
- Package.swift
- MockTelemetryHTTPFetcher
- GPUType
- ComfyWebView
- FLXCardStyle.swift
- TelemetryService
- AppError
- View
- CodingKeys
- NotifyingIdleWatchdogAdapter
- .text
- String
- TelemetryServiceError
- .establishTunnelAndBootstrap
- FLXSecureField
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
- AnyFLXBadgeStyle
- UpdateSheet
- AppUpdateService
- FLXProgressViewVariant
- .savedAccountsCard
- AnyFLXCollapsibleStyle
- FLXRadiusScale
- comfyColab_Notebook/comfycolab/tunnel.py
- AnyFLXFieldLabelStyle
- .savedAccountsCard
- FLXSkeletonStyle.swift
- FLXTypography
- .raceTunnelReadinessOrExit
- FLXTextEditor
- SwiftUI
- FLXAvatarSize
- CodingKeys
- FLXTheme
- Foundation
- FLXItemStyle.swift
- View
- FLXButtonStyleBody
- FLXTextField
- AppUpdateError
- AnyView
- Configuration
- AnyFLXItemStyle
- AnyFLXItemDescriptionStyle
- FLXSecureField
- AnyFLXItemTitleStyle
- ColabAuthStatus
- AppState
- ColabAccountVaultError
- FLXCardDescription
- FLXDefaultItemMediaStyleBody
- WebViewNavigationDecision
- EnvironmentValues
- .liveFetchData
- FLXOpacity
- DownloadBannerState

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 277 edges
2. `ColabOrchestrator` - 139 edges
3. `DashboardView` - 46 edges
4. `MockTunnelFactory` - 44 edges
5. `AppController` - 41 edges
6. `TelemetrySnapshot` - 38 edges
7. `AppLanguage` - 36 edges
8. `ColabOrchestratorTests` - 36 edges
9. `FLXButton` - 34 edges
10. `FLXComfyCardStyle` - 34 edges

## Surprising Connections (you probably didn't know these)
- `testSemanticVersionParsingAndComparison()` --calls--> `SemanticVersion`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Tests/ComfyColabCoreTests/AppUpdateServiceTests.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Services/AppUpdateService.swift
- `.report` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/AccountSetupView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.metricsCard` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.body` --calls--> `DashboardView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift
- `.body` --calls--> `SettingsView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/SettingsView.swift

## Import Cycles
- None detected.

## Communities (365 total, 270 thin omitted)

### Community 1 - "ComfyColab_App/scripts/local_connect.py"
Cohesion: 0.07
Nodes (23): check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), show_success_card(), start_tunnel_service(), wait_for_port(), build_ssh_forward_command() (+15 more)

### Community 2 - "json"
Cohesion: 0.07
Nodes (17): main(), run_doctor(), load_model_subfolders(), enable_tcmalloc(), filter_torch_requirements(), find_tcmalloc_path(), _get_gpu_compute_capability(), get_pytorch_cuda_index_url() (+9 more)

### Community 4 - "ComfyColab_App/comfycolab/ssh_tunnel.py"
Cohesion: 0.08
Nodes (22): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+14 more)

### Community 5 - "AppStringKey"
Cohesion: 0.01
Nodes (271): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+263 more)

### Community 6 - "steps"
Cohesion: 0.10
Nodes (20): jobs, verify-python, python-version, version-dir, name, on, pull_request, push (+12 more)

### Community 8 - "subprocess"
Cohesion: 0.04
Nodes (51): load_model_subfolders(), _compute_requirements_stamp(), create_compact_nodes_backup(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head() (+43 more)

### Community 10 - "PreFlightService"
Cohesion: 0.08
Nodes (15): AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL (+7 more)

### Community 11 - "AppController"
Cohesion: 0.09
Nodes (9): AppController, ComfyColabApp, .body, .report, .heroPrimaryActionColumn, MenuBarView, .actionsSection, .language (+1 more)

### Community 14 - "PTYOutputParser"
Cohesion: 0.07
Nodes (15): ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYSignal, bootstrapStage, colabAuthRequired (+7 more)

### Community 15 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.08
Nodes (18): download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders(), run_downloader_ui() (+10 more)

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (21): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+13 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "MockTunnelFactory"
Cohesion: 0.05
Nodes (31): ColabOrchestrator, .canForceStopRemoteRuntime, AsyncSessionDiscovery, ColabOrchestratorTests, CountingSessionDiscovery, .discoverCallCount, InlineIdleWatchdog, InlineTelemetryMonitor (+23 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "ComfyColab_App/comfycolab/sync_daemon.py"
Cohesion: 0.09
Nodes (17): main(), run_doctor(), run_download(), run_serve_headless(), run_sync_daemons_cmd(), _get_preferred_backup_path(), _is_pid_alive(), _read_pid_file() (+9 more)

### Community 23 - "DashboardView"
Cohesion: 0.06
Nodes (23): MenuBarStatusLabel, .body, .compactLabel, .iconName, LiquidGlassFormatters, DashboardView, .activeReconnectAttempt, .body (+15 more)

### Community 24 - ".init"
Cohesion: 0.10
Nodes (9): BrowserOpening, CommandTimeoutError, timedOut, CommandTimeoutExecutor, IdleWatchdogMonitoring, LocalHealthProbing, TelemetryMonitoring, URLSessionHealthProbe (+1 more)

### Community 26 - "AppLanguage"
Cohesion: 0.10
Nodes (19): DashboardSection, account, .id, logs, overview, .symbolName, workspace, LogFilterLevel (+11 more)

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 36 - "markdown_sections.py"
Cohesion: 0.14
Nodes (8): _anchor(), _link_labels(), _main(), replace_section(), SectionCandidate, SectionDiagnostic, SectionReplacementError, validate_section_selector()

### Community 37 - "Coordinator"
Cohesion: 0.15
Nodes (4): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator

### Community 38 - "AppSettings"
Cohesion: 0.21
Nodes (4): .isDrivePathValid, .isSessionNameValid, AppSettings, .localPortProbeRange

### Community 41 - "View"
Cohesion: 0.14
Nodes (9): Color, BrandAvatarIconView, .body, FLXComfyCardStyleBody, .body, LiquidGlassChromeModifier, LiquidGlassPillModifier, View (+1 more)

### Community 45 - "FLXFormFieldStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXFormFieldDescriptionStyle, AnyFLXFormFieldErrorStyle, AnyFLXFormFieldStyle, EnvironmentValues, .flxFormFieldDescriptionStyle (+23 more)

### Community 46 - "ColabAuthService"
Cohesion: 0.16
Nodes (9): ColabAuthError, .errorDescription, signOutFailed, ColabAuthService, ColabComputeUsage, .estimatedHoursRemaining, .formattedCompactSummary, KeychainTokenProbing (+1 more)

### Community 47 - "FLXButton"
Cohesion: 0.15
Nodes (10): FLXButton, LiquidGlassContainer, .body, ComfyWebView, .body, .endpointPill, .glassToolbar, .resetZoomButton (+2 more)

### Community 50 - "shutil"
Cohesion: 0.04
Nodes (37): _compute_requirements_stamp(), create_compact_nodes_backup(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url(), _get_preferred_backup_path() (+29 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.08
Nodes (13): DarwinPTYHandle, .processIdentifier, PTYHandleProtocol, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed (+5 more)

### Community 58 - "ModelDownloaderSheet"
Cohesion: 0.12
Nodes (14): ModelDownloaderSheet, .accentColor, .batchEntryCount, .currentRequest, .headerView, .isFilenameValid, .isFolderValid, .isFormValid (+6 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.15
Nodes (5): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop

### Community 61 - "StubAuthCommandRunner"
Cohesion: 0.16
Nodes (4): ColabAuthServiceTests, StubAuthCommandRunner, .invocations, StubTokenProbe

### Community 62 - "AuthPromptSheet"
Cohesion: 0.08
Nodes (21): FLXTextFieldGroup, FLXTextFieldGroupAddon, .body, AuthPromptPresentation, colabOAuth, driveMount, .id, AuthPromptSheet (+13 more)

### Community 64 - "Equatable"
Cohesion: 0.13
Nodes (12): AppReleaseInfo, AppUpdateState, available, checking, downloading, failed, idle, installing (+4 more)

### Community 66 - "TestHeadlessAndPreMountDrive"
Cohesion: 0.09
Nodes (5): launch_headless(), start_detached_sync_daemons(), kill_existing_processes(), _stop_pid_file(), TestHeadlessAndPreMountDrive

### Community 67 - "AppState"
Cohesion: 0.07
Nodes (27): AppState, bootstrapping, error, .hasRemoteRuntime, idle, .isActiveSession, preFlight, provisioning (+19 more)

### Community 68 - ".buildTunnelArguments"
Cohesion: 0.20
Nodes (4): PortProbing, SocketPortProbe, MockPortProbe, Darwin

### Community 69 - "ColabSessionRecord"
Cohesion: 0.20
Nodes (10): ColabSessionRecord, .name, DiscoverySource, cli, sessionsJson, DownloadMode, batch, single (+2 more)

### Community 71 - "TelemetrySnapshot"
Cohesion: 0.13
Nodes (12): TelemetrySnapshot, .hasActiveQueueWork, .ramUsageRatio, .vramUsageRatio, .ramTotalGB, .ramTotalMB, .ramUsedGB, .ramUsedMB (+4 more)

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "SettingsView"
Cohesion: 0.15
Nodes (10): .languageSwitchPill, SettingsView, .body, .footerBar, .isFormValid, .isIdleMinutesValid, .isPortValid, .language (+2 more)

### Community 76 - "MockTelemetryHTTPFetcher"
Cohesion: 0.18
Nodes (3): MockTelemetryHTTPFetcher, .requestedURLs, TelemetryAndWatchdogTests

### Community 77 - "GPUType"
Cohesion: 0.13
Nodes (10): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+2 more)

### Community 79 - "FLXCardStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXCardDescriptionStyle, AnyFLXCardStyle, AnyFLXCardTitleStyle, EnvironmentValues, .flxCardDescriptionStyle (+23 more)

### Community 80 - "TelemetryService"
Cohesion: 0.26
Nodes (4): TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryService, URLSessionTelemetryFetcher

### Community 83 - "AppError"
Cohesion: 0.14
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 84 - "View"
Cohesion: 0.06
Nodes (34): FLXCardFooter, .body, FLXItem, FLXItemActions, .body, FLXItemContent, .body, FLXItemDescription (+26 more)

### Community 91 - "CodingKeys"
Cohesion: 0.15
Nodes (13): CodingKeys, autoCheckForUpdates, driveDataPath, enableOutputToInputSync, extraArgs, idleStopMinutes, installVideoNodes, language (+5 more)

### Community 93 - ".text"
Cohesion: 0.12
Nodes (39): FLXBadge, FLXCard, FLXCardContent, .body, FLXCardHeader, .body, FLXCardTitle, FLXFieldLabel (+31 more)

### Community 94 - "String"
Cohesion: 0.15
Nodes (6): GPUType, .vramSpecBadge, String, .emailInitials, GitHubReleasePayload, Asset

### Community 95 - "TelemetryServiceError"
Cohesion: 0.18
Nodes (4): TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload

### Community 96 - ".establishTunnelAndBootstrap"
Cohesion: 0.16
Nodes (3): ColabSessionDiscovery, SessionDiscovering, PreFlightCommandRunning

### Community 98 - "FLXSecureField"
Cohesion: 0.10
Nodes (17): FLXSecureTextFieldGroup, .body, .body, AnyFLXTextFieldGroupStyle, EnvironmentValues, .flxTextFieldGroupStyle, FLXDefaultTextFieldGroupStyle, FLXDefaultTextFieldGroupStyleBody (+9 more)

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

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.08
Nodes (20): .body, FLXBadgeVariant, destructive, outline, primary, secondary, AnyFLXBadgeStyle, EnvironmentValues (+12 more)

### Community 135 - "UpdateSheet"
Cohesion: 0.12
Nodes (14): LiquidGlassCanvasBackdrop, .body, LiquidGlassPalette, .detailSurface, .body, .body, UpdateSheet, .availableReleaseForAction (+6 more)

### Community 136 - "AppUpdateService"
Cohesion: 0.22
Nodes (5): AppUpdateInstallOutcome, openedDMG, willRelaunch, AppUpdateService, .currentBundleVersionString

### Community 299 - "FLXProgressViewVariant"
Cohesion: 0.09
Nodes (16): .body, FLXProgressViewVariant, destructive, primary, secondary, AnyFLXProgressViewStyle, EnvironmentValues, .flxProgressViewStyleOverride (+8 more)

### Community 300 - ".savedAccountsCard"
Cohesion: 0.16
Nodes (10): FLXAvatar, FLXAvatarFallback, .body, FLXItemGroup, .body, .googleAccountCard, .preFlightCard, .savedAccountsCard (+2 more)

### Community 301 - "AnyFLXCollapsibleStyle"
Cohesion: 0.09
Nodes (13): FLXCollapsible, .body, .isExpanded, AnyFLXCollapsibleStyle, EnvironmentValues, .flxCollapsibleStyleOverride, FLXCollapsibleMetrics, FLXCollapsibleStyle (+5 more)

### Community 302 - "FLXRadiusScale"
Cohesion: 0.12
Nodes (10): FLXBorderWidth, FLXRadiusScale, .full, .lg, .md, .sm, .xl, .xxl (+2 more)

### Community 303 - "comfyColab_Notebook/comfycolab/tunnel.py"
Cohesion: 0.08
Nodes (19): _flatten_directory_safely(), migrate_and_flatten_storage(), build_comfyui_launch_args(), ensure_pixaroma_latest(), stop_ssh_tunnel_processes(), cleanup_duplicate_encoded_files(), build_comfyui_launch_args(), check_port_open() (+11 more)

### Community 304 - "AnyFLXFieldLabelStyle"
Cohesion: 0.11
Nodes (13): .body, FLXFieldLabelOrientation, horizontal, vertical, AnyFLXFieldLabelStyle, EnvironmentValues, .flxFieldLabelStyleOverride, FLXFieldLabelStyle (+5 more)

### Community 305 - ".savedAccountsCard"
Cohesion: 0.09
Nodes (19): FLXEmpty, FLXEmptyContent, .body, FLXEmptyDescription, FLXEmptyHeader, .body, FLXEmptyMedia, FLXEmptyMediaVariant (+11 more)

### Community 306 - "FLXSkeletonStyle.swift"
Cohesion: 0.13
Nodes (13): .body, AnyFLXSkeletonStyle, EnvironmentValues, .flxSkeletonStyle, FLXDefaultSkeletonStyle, FLXDefaultSkeletonStyleBody, .body, .opacity (+5 more)

### Community 307 - "FLXTypography"
Cohesion: 0.06
Nodes (25): .body, AnyFLXToggleStyle, EnvironmentValues, .flxToggleStyleOverride, FLXToggleStyle, FLXToggleStyleOverrideKey, FLXToggleStyleBody, .body (+17 more)

### Community 308 - ".raceTunnelReadinessOrExit"
Cohesion: 0.16
Nodes (5): TaskBag, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator

### Community 309 - "FLXTextEditor"
Cohesion: 0.12
Nodes (12): FLXTextEditor, .baseHeight, .body, .borderColor, .borderWidth, .height, FLXTextEditorMetrics, .textVerticalInset (+4 more)

### Community 310 - "SwiftUI"
Cohesion: 0.20
Nodes (6): AppKit, Combine, ComfyColabCore, SwiftUI, UserNotifications, WebKit

### Community 311 - "FLXAvatarSize"
Cohesion: 0.06
Nodes (31): .body, FLXAvatarBadge, .body, FLXAvatarGroup, .body, FLXAvatarGroupCount, .body, FLXAvatarGroupCountBody (+23 more)

### Community 312 - "CodingKeys"
Cohesion: 0.14
Nodes (13): CodingKeys, browserDownloadURL, name, size, CodingKeys, assets, body, draft (+5 more)

### Community 313 - "FLXTheme"
Cohesion: 0.18
Nodes (6): FLXTheme, EnvironmentValues, .flxTheme, FLXThemeKey, View, FLXColorTokens

### Community 314 - "Foundation"
Cohesion: 0.09
Nodes (11): SavedAccountStoring, SavedColabAccount, .id, UserDefaultsSavedAccountStore, ColabAuthServicing, testSemanticVersionParsingAndComparison(), MockFetcherError, connectionRefused (+3 more)

### Community 316 - "FLXItemStyle.swift"
Cohesion: 0.19
Nodes (12): FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding, FLXItemDescriptionStyleKey, FLXItemMediaStyleKey, FLXItemMetrics (+4 more)

### Community 317 - "View"
Cohesion: 0.19
Nodes (10): FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyleBody, .body, FLXDefaultItemTitleStyleBody, .body, FLXItemDescriptionStyleConfiguration, FLXItemSeparatorStyleConfiguration (+2 more)

### Community 318 - "FLXButtonStyleBody"
Cohesion: 0.07
Nodes (23): .body, FLXButtonVariant, ghost, link, outline, primary, secondary, AnyFLXButtonStyle (+15 more)

### Community 319 - "FLXTextField"
Cohesion: 0.21
Nodes (5): FLXTextField, .body, .borderColor, .borderWidth, FLXTextFieldMetrics

### Community 320 - "AppUpdateError"
Cohesion: 0.16
Nodes (10): AppUpdateError, checksumMismatch, installFailed, invalidBundle, invalidResponse, network, noCompatibleAsset, noPublishedRelease (+2 more)

### Community 321 - "AnyView"
Cohesion: 0.21
Nodes (6): .body, AnyFLXItemSeparatorStyle, FLXDefaultItemSeparatorStyle, FLXItemSeparatorStyle, Content, .body

### Community 322 - "Configuration"
Cohesion: 0.29
Nodes (4): .body, AnyFLXItemMediaStyle, FLXDefaultItemMediaStyle, FLXItemMediaStyle

### Community 323 - "AnyFLXItemStyle"
Cohesion: 0.27
Nodes (4): .body, AnyFLXItemStyle, FLXDefaultItemStyle, FLXItemStyle

### Community 324 - "AnyFLXItemDescriptionStyle"
Cohesion: 0.24
Nodes (4): .body, AnyFLXItemDescriptionStyle, FLXDefaultItemDescriptionStyle, FLXItemDescriptionStyle

### Community 325 - "FLXSecureField"
Cohesion: 0.21
Nodes (5): FLXSecureField, .body, .borderColor, .borderWidth, FLXSecureFieldMetrics

### Community 326 - "AnyFLXItemTitleStyle"
Cohesion: 0.28
Nodes (4): .body, AnyFLXItemTitleStyle, FLXDefaultItemTitleStyle, FLXItemTitleStyle

### Community 327 - "ColabAuthStatus"
Cohesion: 0.20
Nodes (8): ColabAuthStatus, checking, .email, error, .isSignedIn, signedIn, signedOut, unknown

### Community 328 - "AppState"
Cohesion: 0.33
Nodes (4): AppState, .accentColor, .macroStageIndex, .symbolName

### Community 329 - "ColabAccountVaultError"
Cohesion: 0.33
Nodes (6): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError

### Community 331 - "FLXDefaultItemMediaStyleBody"
Cohesion: 0.29
Nodes (6): FLXDefaultItemMediaStyleBody, .body, .mediaDiameter, FLXItemMediaStyleConfiguration, Content, .body

### Community 332 - "WebViewNavigationDecision"
Cohesion: 0.33
Nodes (5): WebViewNavigationDecision, allow, cancel, download, openExternally

### Community 334 - "EnvironmentValues"
Cohesion: 0.33
Nodes (6): EnvironmentValues, .flxItemDescriptionStyle, .flxItemMediaStyle, .flxItemSeparatorStyle, .flxItemStyle, .flxItemTitleStyle

### Community 359 - "DownloadBannerState"
Cohesion: 0.50
Nodes (4): DownloadBannerState, downloading, failed, saved

## Knowledge Gaps
- **686 isolated node(s):** `overview`, `workspace`, `account`, `logs`, `.id` (+681 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 1543 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **270 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AppStringKey` connect `AppStringKey` to `AppState`, `PTYSessionState`, `AppStrings`, `AppLanguage`, `.text`?**
  _High betweenness centrality (0.165) - this node is a cross-community bridge._
- **Are the 39 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 39 INFERRED edges - model-reasoned connections that need verification._
- **What connects `overview`, `workspace`, `account` to the rest of the system?**
  _686 weakly-connected nodes found - possible missing edges._
- **Should `ComfyColab_App/scripts/local_connect.py` be split into smaller, more focused modules?**
  _Cohesion score 0.0693815987933635 - nodes in this community are weakly interconnected._
- **Why does `SwiftUI` connect `SwiftUI` to `AnyFLXBadgeStyle`, `FLXEmptyStyle.swift`, `View`, `FLXProgressViewVariant`, `AnyFLXCollapsibleStyle`, `FLXFormFieldStyle.swift`, `AnyFLXFieldLabelStyle`, `.savedAccountsCard`, `FLXSkeletonStyle.swift`, `FLXTypography`, `FLXTextEditor`, `FLXAvatarSize`, `FLXTheme`, `FLXItemStyle.swift`, `AuthPromptSheet`, `FLXTextField`, `FLXButtonStyleBody`, `FLXSecureField`, `FLXCardStyle.swift`, `View`, `.text`, `FLXSecureField`?**
  _High betweenness centrality (0.078) - this node is a cross-community bridge._
- **Should `json` be split into smaller, more focused modules?**
  _Cohesion score 0.07293868921775898 - nodes in this community are weakly interconnected._
- **Why does `BootstrapStage` connect `AppState` to `Equatable`, `.establishTunnelAndBootstrap`, `AppStringKey`, `ColabSessionRecord`, `PTYOutputParser`, `AppError`, `PTYSessionState`, `AppLanguage`?**
  _High betweenness centrality (0.076) - this node is a cross-community bridge._