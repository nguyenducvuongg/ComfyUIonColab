# Graph Report - ComfyColab  (2026-12-24)

## Corpus Check
- 177 files · ~179,374 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 4446 nodes · 9870 edges · 416 communities (122 shown, 294 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 1091 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `373c38fb`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- json
- MockTunnelFactory
- ComfyColab_App/tests/test_comfycolab.py
- ComfyColab_App/comfycolab/ssh_tunnel.py
- AppStringKey
- steps
- DriveFileService
- ComfyColab_App/comfycolab/custom_nodes.py
- PreFlightService
- InMemoryTailscaleAuthKeyStore
- PTYOutputParser
- check_secrets.py
- comfyColab_Notebook/comfycolab/ssh_tunnel.py
- common.sh
- View
- steps
- shutil
- ComfyColab_App/comfycolab/tunnel.py
- DashboardView
- .init
- BootProfile
- training.py
- AppLanguage
- FLXEmptyStyle.swift
- .text
- .establishTunnelAndBootstrap
- PortProbing
- StorageHealthSnapshot
- Sendable
- AppDelegate
- View
- ColabAuthStatus
- TestDownloaderAndCuda
- FLXFormFieldStyle.swift
- ColabAuthService
- ComfyWebView
- os
- PTYSessionState
- ComfyColab_App/comfycolab/__init__.py
- IdleWatchdog
- AnyView
- AnyFLXAvatarStyle
- String
- TestHeadlessAndPreMountDrive
- Equatable
- BootstrapStage
- TelemetrySnapshot
- EnvironmentValues
- base
- AppSettings
- Package.swift
- GPUType
- .savedAccountsCard
- Configuration
- ModelDownloaderSheet
- AppError
- View
- CodingKeys
- AppController
- comfyColab_Notebook/comfycolab/downloader.py
- .streamStdout
- Foundation
- ColabOrchestrator
- FLXSecureField
- targets
- AppReleaseInfo
- LoRAModelFamily
- project.yml
- ComfyColab
- TestSSHTailscaleAndLocalConnect
- TestSSHTailscaleAndLocalConnect
- ComfyColabCore
- Coordinator
- .run
- TestRequirementFiltersPixaromaAndBackup
- ComfyColabCoreTests
- TestConfigAndNotebooks
- FLXAvatarSize
- EnvironmentKey
- TestConfigAndNotebooks
- TestStorageAndSymlinks
- AppUpdateService
- remote_bootstrap.sh
- FLXButtonStyleBody
- build_dmg.sh
- build_app.sh
- TrainingMockPTYHandle
- comfycolab
- comfycolab
- AnyFLXBadgeStyle
- ComfyWebViewModel
- StubAuthCommandRunner
- comfyColab_Notebook/comfycolab/custom_nodes.py
- TelemetryService
- AppUpdateError
- LiveDownloadDelegate
- AnyFLXItemMediaStyle
- FLXProgressViewVariant
- AnyFLXToggleStyle
- AnyFLXCollapsibleStyle
- AnyFLXFieldLabelStyle
- AuthPromptSheet
- FLXSkeletonStyle.swift
- FLXTypography
- .raceTunnelReadinessOrExit
- FLXTextEditor
- SwiftUI
- CodingKeys
- FLXRadiusScale
- FLXDefaultItemMediaStyleBody
- Equatable
- FLXItemStyle.swift
- View
- CodingKeys
- TelemetryTaskHolder
- Configuration
- BootStageTiming
- AnyFLXItemStyle
- WebViewNavigationHelper
- AnyFLXItemTitleStyle
- NotifyingIdleWatchdogAdapter
- AppStrings
- CoreGraphics
- MockTelemetryHTTPFetcher
- SessionMode
- FLXTextField
- ControlMasterError
- LogConsoleView
- FLXOpacity
- ModelDownloadError
- EnvironmentValues
- CodingKeys
- AppUpdateState
- AppUpdateService.swift
- .horizontalPadding
- CodingKeys
- TestPatchesSecurityAndIdempotency
- CodingKeys
- FLXCardDescription
- TestSecretScanner
- GitHubReleasePayload
- CodingKey
- FLXDefaultCardStyleBody
- CodingKeys
- CodingKeys
- FLXAvatarImage

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 392 edges
2. `ColabOrchestrator` - 190 edges
3. `AppLanguage` - 63 edges
4. `MockTunnelFactory` - 48 edges
5. `AppController` - 46 edges
6. `FLXButton` - 45 edges
7. `TelemetrySnapshot` - 44 edges
8. `FLXComfyCardStyle` - 44 edges
9. `AppSettings` - 42 edges
10. `FLXCard` - 42 edges

## Surprising Connections (you probably didn't know these)
- `testSemanticVersionParsingAndComparison()` --calls--> `SemanticVersion`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Tests/ComfyColabCoreTests/AppUpdateServiceTests.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Services/AppUpdateService.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.report` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/AccountSetupView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.metricsCard` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.body` --calls--> `DashboardView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift

## Import Cycles
- None detected.

## Communities (416 total, 294 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.09
Nodes (12): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting, KeychainColabAccountVault (+4 more)

### Community 1 - "json"
Cohesion: 0.07
Nodes (19): main(), run_cleanup(), run_doctor(), run_download(), run_drive_fs(), run_serve_headless(), run_serve_training(), run_sync_daemons_cmd() (+11 more)

### Community 2 - "MockTunnelFactory"
Cohesion: 0.05
Nodes (29): AsyncSessionDiscovery, ColabOrchestratorTests, CountingSessionDiscovery, .discoverCallCount, InlineIdleWatchdog, InlineTelemetryMonitor, InMemorySavedAccountStore, LockedRecorder (+21 more)

### Community 4 - "ComfyColab_App/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (23): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+15 more)

### Community 5 - "AppStringKey"
Cohesion: 0.01
Nodes (386): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+378 more)

### Community 6 - "steps"
Cohesion: 0.09
Nodes (27): jobs, secret-scan, verify-python, verify-swift, python-version, version-dir, name, on (+19 more)

### Community 7 - "DriveFileService"
Cohesion: 0.08
Nodes (18): DriveExplorerView, .body, .connectedExplorer, .inspectorPane, .quickJumpBar, .treePane, DriveFileError, cancelled (+10 more)

### Community 8 - "ComfyColab_App/comfycolab/custom_nodes.py"
Cohesion: 0.06
Nodes (29): _compute_requirements_stamp(), create_compact_nodes_backup(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head() (+21 more)

### Community 10 - "PreFlightService"
Cohesion: 0.08
Nodes (15): AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL (+7 more)

### Community 11 - "InMemoryTailscaleAuthKeyStore"
Cohesion: 0.09
Nodes (10): GPUType, .vramSpecBadge, String, .emailInitials, InMemoryTailscaleAuthKeyStore, KeychainTailscaleAuthKeyStore, TailscaleSecretStoreError, .errorDescription (+2 more)

### Community 14 - "PTYOutputParser"
Cohesion: 0.08
Nodes (14): ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYSignal, bootstrapStage, colabAuthRequired (+6 more)

### Community 15 - "check_secrets.py"
Cohesion: 0.05
Nodes (39): classify_entry_kind(), delete_entry(), _disk_stats(), DriveFSError, is_protected_rel_path(), list_directory(), make_directory(), move_entry() (+31 more)

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.08
Nodes (22): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+14 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "View"
Cohesion: 0.06
Nodes (20): MenuBarStatusLabel, .body, .compactLabel, .iconName, FLXCardFooter, .body, FLXSkeleton, LiquidGlassFormatters (+12 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "shutil"
Cohesion: 0.07
Nodes (26): _is_pid_alive(), _read_pid_file(), _server_alive(), create_telemetry_server(), do_GET(), _write_json(), detect_active_trainer_process(), main() (+18 more)

### Community 21 - "ComfyColab_App/comfycolab/tunnel.py"
Cohesion: 0.10
Nodes (14): build_comfyui_launch_args(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), _launch_detached_server(), run_comfyui(), show_ssh_tailscale_card() (+6 more)

### Community 23 - "DashboardView"
Cohesion: 0.06
Nodes (26): LiquidGlassCanvasBackdrop, .body, LiquidGlassPalette, DashboardView, .activeReconnectAttempt, .body, .canShowTelemetry, .dashboardToolbarContent (+18 more)

### Community 24 - ".init"
Cohesion: 0.07
Nodes (17): ColabSessionRecord, .canReattach, .name, .stopIdentifier, BrowserOpening, ColabSessionDiscovery, CommandTimeoutError, timedOut (+9 more)

### Community 26 - "BootProfile"
Cohesion: 0.05
Nodes (35): DashboardSection, account, drive, .id, logs, overview, .symbolName, workspace (+27 more)

### Community 27 - "training.py"
Cohesion: 0.07
Nodes (22): _ensure_symlink(), collect_queue_payload(), collect_system_stats(), query_nvidia_smi(), read_linux_meminfo_bytes(), _atomic_copy(), build_training_launch_command(), _clone_or_update_repo() (+14 more)

### Community 29 - "AppLanguage"
Cohesion: 0.07
Nodes (20): RemoteSessionItemRow, StopAllSessionsAlertModifier, StopVerificationBannerCard, .resolvedPresentation, UnlistedAssignmentsCallout, .body, View, UpdateSheet (+12 more)

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 32 - ".text"
Cohesion: 0.10
Nodes (53): FLXBadge, FLXButton, FLXCard, FLXCardContent, .body, FLXCardHeader, .body, FLXCardTitle (+45 more)

### Community 34 - ".establishTunnelAndBootstrap"
Cohesion: 0.13
Nodes (3): LocalHealthProbing, ReadinessProbeGate, URLSessionHealthProbe

### Community 35 - "PortProbing"
Cohesion: 0.20
Nodes (4): PortProbing, SocketPortProbe, MockPortProbe, Darwin

### Community 36 - "StorageHealthSnapshot"
Cohesion: 0.09
Nodes (17): OptimizationAdvisorCard, OptimizationAdvisor, OptimizationHint, OptimizationHintSeverity, info, tip, warning, OptimizationQuickAction (+9 more)

### Community 39 - "AppDelegate"
Cohesion: 0.12
Nodes (3): AppDelegate, AppNotificationDispatcher, UserNotifications

### Community 41 - "View"
Cohesion: 0.10
Nodes (15): Color, AppState, .accentColor, .macroStageIndex, .symbolName, BrandAvatarIconView, .body, FLXComfyCardStyleBody (+7 more)

### Community 43 - "ColabAuthStatus"
Cohesion: 0.22
Nodes (8): ColabAuthStatus, checking, .email, error, .isSignedIn, signedIn, signedOut, unknown

### Community 45 - "FLXFormFieldStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXFormFieldDescriptionStyle, AnyFLXFormFieldErrorStyle, AnyFLXFormFieldStyle, EnvironmentValues, .flxFormFieldDescriptionStyle (+23 more)

### Community 46 - "ColabAuthService"
Cohesion: 0.16
Nodes (7): ColabAuthService, ColabAuthServicing, ColabComputeUsage, .estimatedHoursRemaining, .formattedCompactSummary, KeychainTokenProbing, SecurityKeychainTokenProbe

### Community 47 - "ComfyWebView"
Cohesion: 0.13
Nodes (9): ComfyWebView, .activeViewModel, .body, .comfyPaneActive, .effectiveRootURL, .glassToolbar, .isTailscaleRouteActive, .reelPaneActive (+1 more)

### Community 50 - "os"
Cohesion: 0.04
Nodes (41): main(), run_doctor(), load_model_subfolders(), clone_or_update_comfyui(), enable_tcmalloc(), ensure_transformers_compatibility(), filter_torch_requirements(), find_tcmalloc_path() (+33 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.06
Nodes (15): DarwinPTYHandle, .processIdentifier, PTYHandleProtocol, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed (+7 more)

### Community 58 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.04
Nodes (44): download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders(), clone_or_update_comfyui() (+36 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.15
Nodes (5): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop

### Community 61 - "AnyView"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemSeparatorStyle, FLXDefaultItemSeparatorStyle, FLXItemSeparatorStyle, FLXItemSeparatorStyleKey

### Community 62 - "AnyFLXAvatarStyle"
Cohesion: 0.14
Nodes (13): .body, AnyFLXAvatarStyle, EnvironmentValues, .flxAvatarStyle, FLXAvatarStyle, FLXAvatarStyleConfiguration, Content, .body (+5 more)

### Community 65 - "String"
Cohesion: 0.10
Nodes (7): .batchEntryCount, .isFilenameValid, .isSingleURLValid, ModelDownloadRequest, .isValid, SSHCommandBuilder, SSHCommandBuilderTests

### Community 66 - "TestHeadlessAndPreMountDrive"
Cohesion: 0.05
Nodes (3): TestHeadlessAndPreMountDrive, TestRequirementFiltersPixaromaAndBackup, fake_run()

### Community 67 - "Equatable"
Cohesion: 0.11
Nodes (16): AppState, bootstrapping, error, .hasRemoteRuntime, idle, .isActiveSession, preFlight, provisioning (+8 more)

### Community 68 - "BootstrapStage"
Cohesion: 0.14
Nodes (13): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+5 more)

### Community 69 - "TelemetrySnapshot"
Cohesion: 0.05
Nodes (39): DiscoverySource, cli, sessionsJson, DownloadMode, batch, single, StopVerificationResult, remainingActive (+31 more)

### Community 71 - "EnvironmentValues"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemDescriptionStyle, FLXDefaultItemDescriptionStyle, FLXItemDescriptionStyle, FLXItemDescriptionStyleKey

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "AppSettings"
Cohesion: 0.09
Nodes (17): .languageSwitchPill, SettingsView, .body, .isDrivePathValid, .isFormValid, .isIdleMinutesValid, .isPortValid, .isSessionNameValid (+9 more)

### Community 77 - "GPUType"
Cohesion: 0.16
Nodes (10): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+2 more)

### Community 78 - ".savedAccountsCard"
Cohesion: 0.10
Nodes (24): FLXAvatar, FLXAvatarFallback, .body, FLXEmpty, FLXEmptyContent, .body, FLXEmptyDescription, FLXEmptyHeader (+16 more)

### Community 79 - "Configuration"
Cohesion: 0.14
Nodes (12): .body, AnyFLXCardDescriptionStyle, AnyFLXCardStyle, AnyFLXCardTitleStyle, EnvironmentValues, .flxCardDescriptionStyle, .flxCardStyle, .flxCardTitleStyle (+4 more)

### Community 80 - "ModelDownloaderSheet"
Cohesion: 0.15
Nodes (11): ModelDownloaderSheet, .accentColor, .currentRequest, .headerView, .isFolderValid, .isFormValid, .isSessionReady, .language (+3 more)

### Community 83 - "AppError"
Cohesion: 0.13
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 84 - "View"
Cohesion: 0.08
Nodes (25): FLXItem, FLXItemActions, .body, FLXItemContent, .body, FLXItemDescription, FLXItemFooter, .body (+17 more)

### Community 91 - "CodingKeys"
Cohesion: 0.10
Nodes (20): CodingKeys, autoCheckForUpdates, bootProfile, driveDataPath, enableOutputToInputSync, enableSageAttention, enableTailscaleHybrid, extraArgs (+12 more)

### Community 92 - "AppController"
Cohesion: 0.07
Nodes (19): AppController, ComfyColabApp, .body, FLXItemSeparator, AccountSetupView, .authDetailBody, .authTintColor, .body (+11 more)

### Community 93 - "comfyColab_Notebook/comfycolab/downloader.py"
Cohesion: 0.14
Nodes (8): download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), scan_model_folders(), run_downloader_ui(), on_button_click()

### Community 94 - ".streamStdout"
Cohesion: 0.17
Nodes (7): ControlMasterCommandResult, .stderrString, .stdoutString, ControlMasterExecuting, DataAccumulator, LockedErrorBox, .value

### Community 95 - "Foundation"
Cohesion: 0.09
Nodes (11): Combine, testSemanticVersionParsingAndComparison(), BootStageProfilerTests, DriveFileServiceTests, ModelsAndStateTests, OptimizationAdvisorTests, MockFetcherError, connectionRefused (+3 more)

### Community 96 - "ColabOrchestrator"
Cohesion: 0.09
Nodes (4): .accountQuickSwitcherMenuContent, ColabOrchestrator, .canForceStopRemoteRuntime, .preferredWorkspaceURL

### Community 98 - "FLXSecureField"
Cohesion: 0.06
Nodes (22): FLXSecureField, .body, .borderColor, .borderWidth, FLXSecureFieldMetrics, FLXSecureTextFieldGroup, .body, .body (+14 more)

### Community 99 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 100 - "AppReleaseInfo"
Cohesion: 0.23
Nodes (3): AppReleaseInfo, SemanticVersion, .description

### Community 101 - "LoRAModelFamily"
Cohesion: 0.10
Nodes (17): LoRAModelFamily, flux, .id, ponyIllustrious, qwenImage, .recommendedEngine, .recommendedMinimumGPU, sd15 (+9 more)

### Community 106 - "project.yml"
Cohesion: 0.22
Nodes (8): macOS, name, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, settings, targets

### Community 107 - "ComfyColab"
Cohesion: 0.25
Nodes (8): dependencies, platform, settings, sources, type, embed, excludes, ComfyColab

### Community 110 - "ComfyColabCore"
Cohesion: 0.29
Nodes (7): platform, settings, sources, type, sources, path, ComfyColabCore

### Community 111 - "Coordinator"
Cohesion: 0.14
Nodes (4): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator

### Community 112 - ".run"
Cohesion: 0.16
Nodes (8): LockedFlag, .value, ProcessTerminationBox, .wasCancelled, SystemControlMasterExecutor, ControlMasterExecutorTests, LockedBytesRecorder, .lastValue

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

### Community 115 - "TestConfigAndNotebooks"
Cohesion: 0.10
Nodes (3): TestConfigAndNotebooks, TestDownloaderAndCuda, TestStorageAndSymlinks

### Community 116 - "FLXAvatarSize"
Cohesion: 0.12
Nodes (16): FLXAvatarBadge, .body, FLXAvatarGroup, .body, FLXAvatarGroupCount, .body, FLXAvatarGroupCountBody, .body (+8 more)

### Community 117 - "EnvironmentKey"
Cohesion: 0.12
Nodes (14): .body, .body, FLXCardDescriptionStyleConfiguration, FLXCardDescriptionStyleKey, FLXCardStyleKey, FLXCardTitleStyleConfiguration, FLXCardTitleStyleKey, FLXDefaultCardDescriptionStyle (+6 more)

### Community 121 - "remote_bootstrap.sh"
Cohesion: 0.53
Nodes (4): detect_active_session_engine(), detect_active_session_mode(), server_healthy(), remote_bootstrap.sh script

### Community 122 - "FLXButtonStyleBody"
Cohesion: 0.09
Nodes (21): .body, FLXButtonVariant, ghost, link, outline, primary, secondary, AnyFLXButtonStyle (+13 more)

### Community 125 - "TrainingMockPTYHandle"
Cohesion: 0.09
Nodes (9): PTYRunning, LoRATrainingTests, TrainingMockBrowserOpener, TrainingMockCommandRunner, TrainingMockHealthProbe, TrainingMockPortProber, TrainingMockPTYHandle, TrainingMockPTYRunner (+1 more)

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.08
Nodes (20): .body, FLXBadgeVariant, destructive, outline, primary, secondary, AnyFLXBadgeStyle, EnvironmentValues (+12 more)

### Community 131 - "ComfyWebViewModel"
Cohesion: 0.11
Nodes (6): ComfyWebViewModel, DownloadBannerState, downloading, failed, saved, .zoomPercentageText

### Community 132 - "StubAuthCommandRunner"
Cohesion: 0.14
Nodes (4): ColabAuthServiceTests, StubAuthCommandRunner, .invocations, StubTokenProbe

### Community 133 - "comfyColab_Notebook/comfycolab/custom_nodes.py"
Cohesion: 0.05
Nodes (38): _compute_requirements_stamp(), create_compact_nodes_backup(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head() (+30 more)

### Community 134 - "TelemetryService"
Cohesion: 0.19
Nodes (8): TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryService, TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload, URLSessionTelemetryFetcher

### Community 135 - "AppUpdateError"
Cohesion: 0.20
Nodes (10): AppUpdateError, checksumMismatch, installFailed, invalidBundle, invalidResponse, network, noCompatibleAsset, noPublishedRelease (+2 more)

### Community 298 - "AnyFLXItemMediaStyle"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemMediaStyle, FLXDefaultItemMediaStyle, FLXItemMediaStyle, FLXItemMediaStyleKey

### Community 299 - "FLXProgressViewVariant"
Cohesion: 0.09
Nodes (16): .body, FLXProgressViewVariant, destructive, primary, secondary, AnyFLXProgressViewStyle, EnvironmentValues, .flxProgressViewStyleOverride (+8 more)

### Community 300 - "AnyFLXToggleStyle"
Cohesion: 0.16
Nodes (8): .body, AnyFLXToggleStyle, EnvironmentValues, .flxToggleStyleOverride, FLXToggleStyle, FLXToggleStyleOverrideKey, FLXToggleStyleBody, View

### Community 301 - "AnyFLXCollapsibleStyle"
Cohesion: 0.09
Nodes (13): FLXCollapsible, .body, .isExpanded, AnyFLXCollapsibleStyle, EnvironmentValues, .flxCollapsibleStyleOverride, FLXCollapsibleMetrics, FLXCollapsibleStyle (+5 more)

### Community 304 - "AnyFLXFieldLabelStyle"
Cohesion: 0.11
Nodes (13): .body, FLXFieldLabelOrientation, horizontal, vertical, AnyFLXFieldLabelStyle, EnvironmentValues, .flxFieldLabelStyleOverride, FLXFieldLabelStyle (+5 more)

### Community 305 - "AuthPromptSheet"
Cohesion: 0.08
Nodes (20): FLXTextFieldGroup, FLXTextFieldGroupAddon, .body, AuthPromptPresentation, colabOAuth, driveMount, .id, AuthPromptSheet (+12 more)

### Community 306 - "FLXSkeletonStyle.swift"
Cohesion: 0.13
Nodes (13): .body, AnyFLXSkeletonStyle, EnvironmentValues, .flxSkeletonStyle, FLXDefaultSkeletonStyle, FLXDefaultSkeletonStyleBody, .body, .opacity (+5 more)

### Community 307 - "FLXTypography"
Cohesion: 0.14
Nodes (16): FLXFontModifier, FLXTypography, body, callout, caption, caption2, footnote, headline (+8 more)

### Community 308 - ".raceTunnelReadinessOrExit"
Cohesion: 0.21
Nodes (5): TaskBag, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator

### Community 309 - "FLXTextEditor"
Cohesion: 0.12
Nodes (12): FLXTextEditor, .baseHeight, .body, .borderColor, .borderWidth, .height, FLXTextEditorMetrics, .textVerticalInset (+4 more)

### Community 310 - "SwiftUI"
Cohesion: 0.14
Nodes (7): AppKit, ComfyColabCore, CoreImage, CoreImage.CIFilterBuiltins, SwiftUI, UniformTypeIdentifiers, WebKit

### Community 312 - "CodingKeys"
Cohesion: 0.22
Nodes (9): CodingKeys, assets, body, draft, htmlURL, name, prerelease, publishedAt (+1 more)

### Community 313 - "FLXRadiusScale"
Cohesion: 0.11
Nodes (14): FLXTheme, EnvironmentValues, .flxTheme, FLXThemeKey, View, FLXTheme, FLXColorTokens, FLXRadiusScale (+6 more)

### Community 314 - "FLXDefaultItemMediaStyleBody"
Cohesion: 0.29
Nodes (6): FLXDefaultItemMediaStyleBody, .body, .mediaDiameter, FLXItemMediaStyleConfiguration, Content, .body

### Community 315 - "Equatable"
Cohesion: 0.09
Nodes (25): DriveDiskStats, DriveEntryKind, archive, audio, folder, image, model, other (+17 more)

### Community 316 - "FLXItemStyle.swift"
Cohesion: 0.25
Nodes (7): FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding, FLXItemMetrics, FLXItemStyleConfiguration

### Community 317 - "View"
Cohesion: 0.23
Nodes (10): FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyleBody, .body, FLXDefaultItemTitleStyleBody, .body, FLXItemDescriptionStyleConfiguration, FLXItemSeparatorStyleConfiguration (+2 more)

### Community 318 - "CodingKeys"
Cohesion: 0.29
Nodes (7): CodingKeys, endpoint, gpu, id, isOrphaned, source, status

### Community 322 - "BootStageTiming"
Cohesion: 0.30
Nodes (4): BootStageProfiler, .timings, BootStageTiming, .id

### Community 323 - "AnyFLXItemStyle"
Cohesion: 0.24
Nodes (5): .body, AnyFLXItemStyle, FLXDefaultItemStyle, FLXItemStyle, FLXItemStyleKey

### Community 324 - "WebViewNavigationHelper"
Cohesion: 0.11
Nodes (9): .comfyReelURL, .activeURL, WebViewNavigationDecision, allow, cancel, download, openExternally, WebViewNavigationHelper (+1 more)

### Community 326 - "AnyFLXItemTitleStyle"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemTitleStyle, FLXDefaultItemTitleStyle, FLXItemTitleStyle, FLXItemTitleStyleKey

### Community 330 - "CoreGraphics"
Cohesion: 0.25
Nodes (3): FLXBorderWidth, FLXSpacing, CoreGraphics

### Community 331 - "MockTelemetryHTTPFetcher"
Cohesion: 0.18
Nodes (3): MockTelemetryHTTPFetcher, .requestedURLs, TelemetryAndWatchdogTests

### Community 332 - "SessionMode"
Cohesion: 0.19
Nodes (10): SessionKind, comfyUI, loraTraining, SessionMode, comfyUI, .isTraining, .kind, loraTraining (+2 more)

### Community 334 - "FLXTextField"
Cohesion: 0.21
Nodes (5): FLXTextField, .body, .borderColor, .borderWidth, FLXTextFieldMetrics

### Community 335 - "ControlMasterError"
Cohesion: 0.18
Nodes (10): ColabAuthError, .errorDescription, signOutFailed, ControlMasterError, cancelled, controlSocketUnavailable, .errorDescription, ioFailed (+2 more)

### Community 336 - "LogConsoleView"
Cohesion: 0.31
Nodes (4): LogConsoleView, .body, .filteredEntries, .language

### Community 340 - "ModelDownloadError"
Cohesion: 0.22
Nodes (8): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady

### Community 360 - "EnvironmentValues"
Cohesion: 0.33
Nodes (6): EnvironmentValues, .flxItemDescriptionStyle, .flxItemMediaStyle, .flxItemSeparatorStyle, .flxItemStyle, .flxItemTitleStyle

### Community 361 - "CodingKeys"
Cohesion: 0.20
Nodes (10): CodingKeys, base64, height, kind, mimeType, relPath, sizeBytes, text (+2 more)

### Community 367 - "AppUpdateState"
Cohesion: 0.20
Nodes (9): AppUpdateState, available, checking, downloading, failed, idle, installing, openedInstaller (+1 more)

### Community 368 - "AppUpdateService.swift"
Cohesion: 0.29
Nodes (4): AppUpdateInstallOutcome, openedDMG, willRelaunch, TrustedRedirectSessionDelegate

### Community 369 - ".horizontalPadding"
Cohesion: 0.31
Nodes (3): FLXButtonMetrics, .body, .body

### Community 375 - "CodingKeys"
Cohesion: 0.25
Nodes (8): CodingKeys, isDir, isProtected, kind, modifiedTs, name, relPath, sizeBytes

### Community 377 - "CodingKeys"
Cohesion: 0.25
Nodes (8): CodingKeys, driveFreeBytes, driveTotalBytes, fetchedAt, nvmeFreeBytes, nvmeTotalBytes, reclaimableJunkBytes, reclaimableJunkCount

### Community 390 - "CodingKey"
Cohesion: 0.40
Nodes (4): CodingKeys, browserDownloadURL, name, size

### Community 391 - "FLXDefaultCardStyleBody"
Cohesion: 0.40
Nodes (5): FLXCardStyleConfiguration, Content, .body, FLXDefaultCardStyleBody, .body

### Community 392 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, driveFreeBytes, driveTotalBytes, nvmeFreeBytes, nvmeTotalBytes

### Community 393 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, dryRun, freedBytes, removedCount, samplePaths

## Knowledge Gaps
- **976 isolated node(s):** `overview`, `workspace`, `drive`, `account`, `logs` (+971 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 2014 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **294 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `String` connect `InMemoryTailscaleAuthKeyStore` to `MockTunnelFactory`, `ComfyWebViewModel`, `GitHubReleasePayload`, `.init`, `CodingKey`, `DriveFileService`, `CodingKeys`, `AppUpdateError`, `CodingKeys`, `TelemetryService`, `PTYOutputParser`, `View`, `DashboardView`, `.init`, `BootProfile`, `AppLanguage`, `.text`, `.establishTunnelAndBootstrap`, `StorageHealthSnapshot`, `Sendable`, `View`, `ComfyWebView`, `AuthPromptSheet`, `.raceTunnelReadinessOrExit`, `FLXTextEditor`, `PTYSessionState`, `.webView`, `CodingKeys`, `Equatable`, `CodingKeys`, `String`, `BootStageTiming`, `BootstrapStage`, `TelemetrySnapshot`, `WebViewNavigationHelper`, `AppStrings`, `AppSettings`, `SessionMode`, `GPUType`, `.savedAccountsCard`, `FLXTextField`, `LogConsoleView`, `ModelDownloaderSheet`, `ControlMasterError`, `AppError`, `View`, `ModelDownloadError`, `CodingKeys`, `AppController`, `.streamStdout`, `ColabOrchestrator`, `FLXSecureField`, `AppReleaseInfo`, `LoRAModelFamily`, `CodingKeys`, `Coordinator`, `AppUpdateState`, `.run`, `CodingKeys`, `AppUpdateService`, `CodingKeys`, `TrainingMockPTYHandle`, `TelemetryServiceError`?**
  _High betweenness centrality (0.156) - this node is a cross-community bridge._
- **Are the 46 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 46 INFERRED edges - model-reasoned connections that need verification._
- **What connects `overview`, `workspace`, `drive` to the rest of the system?**
  _976 weakly-connected nodes found - possible missing edges._
- **Should `SavedColabAccount` be split into smaller, more focused modules?**
  _Cohesion score 0.08961038961038961 - nodes in this community are weakly interconnected._
- **Why does `AppStringKey` connect `AppStringKey` to `.text`, `BootstrapStage`, `Sendable`, `AppStrings`, `BootProfile`?**
  _High betweenness centrality (0.138) - this node is a cross-community bridge._
- **Should `json` be split into smaller, more focused modules?**
  _Cohesion score 0.07171717171717172 - nodes in this community are weakly interconnected._
- **Why does `SwiftUI` connect `SwiftUI` to `AnyFLXBadgeStyle`, `View`, `AppLanguage`, `FLXEmptyStyle.swift`, `.text`, `View`, `FLXProgressViewVariant`, `AnyFLXToggleStyle`, `AnyFLXCollapsibleStyle`, `FLXFormFieldStyle.swift`, `AnyFLXFieldLabelStyle`, `AuthPromptSheet`, `FLXSkeletonStyle.swift`, `FLXTypography`, `FLXTextEditor`, `FLXRadiusScale`, `View`, `AnyFLXAvatarStyle`, `.savedAccountsCard`, `FLXTextField`, `View`, `FLXSecureField`, `FLXAvatarSize`, `EnvironmentKey`, `FLXButtonStyleBody`?**
  _High betweenness centrality (0.077) - this node is a cross-community bridge._