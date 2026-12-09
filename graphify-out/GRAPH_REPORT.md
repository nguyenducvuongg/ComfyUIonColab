# Graph Report - ComfyColab  (2026-12-09)

## Corpus Check
- 144 files · ~155,580 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 3779 nodes · 8194 edges · 393 communities (106 shown, 287 thin omitted)
- Extraction: 88% EXTRACTED · 12% INFERRED · 0% AMBIGUOUS · INFERRED: 958 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `ec1207a4`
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
- MockPTYHandle
- ComfyColab_App/comfycolab/custom_nodes.py
- PreFlightService
- InMemoryTailscaleAuthKeyStore
- PTYOutputParser
- check_secrets.py
- comfyColab_Notebook/comfycolab/ssh_tunnel.py
- common.sh
- AccountSetupView
- steps
- shutil
- ComfyColab_App/comfycolab/tunnel.py
- DashboardView
- .init
- AppLanguage
- ComfyColab_App/comfycolab/sync_daemon.py
- UpdateSheet
- FLXEmptyStyle.swift
- .text
- .establishTunnelAndBootstrap
- PortProbing
- MockTunnelFactory
- MockAccountVault
- AppDelegate
- View
- ColabSessionRecord
- TestDownloaderAndCuda
- EnvironmentKey
- .stripANSI
- ComfyWebViewModel
- os
- PTYSessionState
- ComfyColab_App/comfycolab/__init__.py
- IdleWatchdog
- AnyView
- FLXAvatarSize
- String
- TestHeadlessAndPreMountDrive
- Equatable
- BootstrapStage
- TelemetrySnapshot
- EnvironmentValues
- base
- AppSettings
- Package.swift
- TelemetryServiceError
- GPUType
- LogConsoleView
- FLXCardStyle.swift
- ModelDownloaderSheet
- AppError
- View
- CodingKeys
- AppController
- comfyColab_Notebook/comfycolab/downloader.py
- PreFlightCommandResult
- PreFlightServiceTests
- .appendLog
- FLXSecureField
- targets
- AppReleaseInfo
- PTYSignal
- project.yml
- ComfyColab
- TestSSHTailscaleAndLocalConnect
- TestSSHTailscaleAndLocalConnect
- ComfyColabCore
- AnyFLXFormFieldDescriptionStyle
- AnyFLXFormFieldStyle
- TestRequirementFiltersPixaromaAndBackup
- ComfyColabCoreTests
- TestConfigAndNotebooks
- TestDownloaderAndCuda
- TestStorageAndSymlinks
- TestConfigAndNotebooks
- TestStorageAndSymlinks
- AppUpdateService
- remote_bootstrap.sh
- FLXButtonStyleBody
- build_dmg.sh
- build_app.sh
- MockPTYHandle
- comfycolab
- comfycolab
- AnyFLXBadgeStyle
- Configuration
- FLXTheme
- comfyColab_Notebook/comfycolab/sync_daemon.py
- TelemetryService.swift
- AppUpdateError
- Error
- AnyFLXItemMediaStyle
- FLXProgressViewVariant
- TestRequirementFiltersPixaromaAndBackup
- AnyFLXCollapsibleStyle
- AnyFLXFieldLabelStyle
- AuthPromptSheet
- FLXSkeletonStyle.swift
- FLXTypography
- .raceTunnelReadinessOrExit
- FLXTextEditor
- SwiftUI
- get_colab_secret
- CodingKeys
- FLXTheme
- FLXDefaultItemMediaStyleBody
- Equatable
- FLXItemStyle.swift
- View
- CodingKeys
- TelemetryTaskHolder
- Configuration
- restore_custom_nodes_backup
- AnyFLXItemStyle
- Coordinator
- AnyFLXItemTitleStyle
- Hashable
- AppStrings
- CoreGraphics
- TelemetryService
- FLXTextField
- FLXOpacity
- ModelDownloadError
- EnvironmentValues
- MockTelemetryHTTPFetcher
- AppUpdateState
- AppUpdateService.swift
- get_colab_secret
- EnvironmentValues
- TestPatchesSecurityAndIdempotency
- TestSecretScanner

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 330 edges
2. `ColabOrchestrator` - 158 edges
3. `AppLanguage` - 48 edges
4. `DashboardView` - 48 edges
5. `MockTunnelFactory` - 48 edges
6. `AppController` - 41 edges
7. `ColabOrchestratorTests` - 40 edges
8. `TelemetrySnapshot` - 38 edges
9. `FLXComfyCardStyle` - 37 edges
10. `FLXButton` - 36 edges

## Surprising Connections (you probably didn't know these)
- `testSemanticVersionParsingAndComparison()` --calls--> `SemanticVersion`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Tests/ComfyColabCoreTests/AppUpdateServiceTests.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Services/AppUpdateService.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `launch_setup()` --indirect_call--> `install_system_dependencies()`  [INFERRED]
  ComfyColab_App/comfycolab/__init__.py → ComfyColab_App/comfycolab/environment.py
- `.body` --calls--> `DashboardView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift
- `.reattachBannerCard` --calls--> `UnlistedAssignmentsCallout`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/AccountSetupView.swift

## Import Cycles
- None detected.

## Communities (393 total, 287 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.09
Nodes (11): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting, KeychainColabAccountVault (+3 more)

### Community 1 - "json"
Cohesion: 0.08
Nodes (18): load_model_subfolders(), _compute_requirements_stamp(), ensure_pixaroma_latest(), install_custom_nodes_requirements(), cleanup_duplicate_encoded_files(), _ensure_symlink(), _flatten_directory_safely(), _has_non_excluded_subdirs() (+10 more)

### Community 2 - "MockTunnelFactory"
Cohesion: 0.23
Nodes (11): LockedRecorder, .events, .sentInputs, .spawnedCommands, MockBrowserOpener, .openedURLs, .invocations, MockHealthProbe (+3 more)

### Community 4 - "ComfyColab_App/comfycolab/ssh_tunnel.py"
Cohesion: 0.11
Nodes (19): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+11 more)

### Community 5 - "AppStringKey"
Cohesion: 0.01
Nodes (324): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+316 more)

### Community 6 - "steps"
Cohesion: 0.10
Nodes (23): jobs, secret-scan, verify-python, python-version, version-dir, name, on, pull_request (+15 more)

### Community 8 - "ComfyColab_App/comfycolab/custom_nodes.py"
Cohesion: 0.06
Nodes (25): create_compact_nodes_backup(), _discover_extra_user_nodes(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url(), _get_preferred_backup_path() (+17 more)

### Community 10 - "PreFlightService"
Cohesion: 0.17
Nodes (7): PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL, .sshDirectoryURL

### Community 11 - "InMemoryTailscaleAuthKeyStore"
Cohesion: 0.11
Nodes (7): InMemoryTailscaleAuthKeyStore, KeychainTailscaleAuthKeyStore, TailscaleAuthKeyStoring, TailscaleSecretStoreError, .errorDescription, keychainFailure, Security

### Community 15 - "check_secrets.py"
Cohesion: 0.07
Nodes (22): Finding, format_findings(), _git_output(), _is_allowed_test_placeholder(), is_forbidden_filename(), _is_test_path(), main(), mask_secret() (+14 more)

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.10
Nodes (17): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+9 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "AccountSetupView"
Cohesion: 0.06
Nodes (18): MenuBarStatusLabel, .body, .compactLabel, .iconName, FLXProgressViewVariant, destructive, primary, secondary (+10 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "shutil"
Cohesion: 0.08
Nodes (19): install_system_dependencies(), build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key() (+11 more)

### Community 21 - "ComfyColab_App/comfycolab/tunnel.py"
Cohesion: 0.09
Nodes (16): stop_ssh_tunnel_processes(), build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), _launch_detached_server() (+8 more)

### Community 23 - "DashboardView"
Cohesion: 0.07
Nodes (22): DashboardSection, account, .id, logs, overview, .symbolName, workspace, DashboardView (+14 more)

### Community 24 - ".init"
Cohesion: 0.08
Nodes (17): SavedAccountStoring, BrowserOpening, ColabOrchestrator, .canForceStopRemoteRuntime, .preferredWorkspaceURL, ColabSessionDiscovery, CommandTimeoutError, timedOut (+9 more)

### Community 26 - "AppLanguage"
Cohesion: 0.07
Nodes (24): GPUType, .vramSpecBadge, .emailInitials, WorkspaceViewMode, comfyReel, comfyUI, .id, split (+16 more)

### Community 27 - "ComfyColab_App/comfycolab/sync_daemon.py"
Cohesion: 0.12
Nodes (15): _is_pid_alive(), _read_pid_file(), run_sync_daemons(), _server_alive(), start_comfyreel_sqlite_sync_daemon(), _sync_worker(), start_custom_nodes_backup_daemon(), _sync_worker() (+7 more)

### Community 29 - "UpdateSheet"
Cohesion: 0.18
Nodes (8): UpdateSheet, .availableReleaseForAction, .currentVersion, .isBusyTransfer, .isUpdateInstallBlocked, .language, .stateTint, .targetGitHubURL

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 32 - ".text"
Cohesion: 0.10
Nodes (50): FLXBadge, FLXButton, FLXCard, FLXCardContent, .body, FLXCardHeader, .body, FLXCardTitle (+42 more)

### Community 35 - "PortProbing"
Cohesion: 0.19
Nodes (4): PortProbing, SocketPortProbe, MockPortProbe, Darwin

### Community 36 - "MockTunnelFactory"
Cohesion: 0.18
Nodes (7): ColabOrchestratorTests, InMemorySavedAccountStore, MockAuthService, .signOutCount, MockCommandRunner, MockSessionDiscovery, .spawnedHandles

### Community 37 - "MockAccountVault"
Cohesion: 0.10
Nodes (5): MockAccountVault, .activeSessionMarker, .deleteCalls, .restoreCalls, .saveCalls

### Community 41 - "View"
Cohesion: 0.09
Nodes (17): Color, FLXColorTokens, AppState, .accentColor, .macroStageIndex, .symbolName, BrandAvatarIconView, .body (+9 more)

### Community 43 - "ColabSessionRecord"
Cohesion: 0.13
Nodes (3): AsyncSessionDiscovery, CountingSessionDiscovery, .discoverCallCount

### Community 45 - "EnvironmentKey"
Cohesion: 0.20
Nodes (10): FLXDefaultFormFieldDescriptionStyleBody, .body, FLXDefaultFormFieldErrorStyleBody, .body, FLXFormFieldDescriptionStyleConfiguration, FLXFormFieldDescriptionStyleKey, FLXFormFieldErrorStyleConfiguration, FLXFormFieldErrorStyleKey (+2 more)

### Community 46 - ".stripANSI"
Cohesion: 0.06
Nodes (25): ColabAuthService, ColabAuthStatus, checking, .email, error, .isSignedIn, signedIn, signedOut (+17 more)

### Community 47 - "ComfyWebViewModel"
Cohesion: 0.08
Nodes (20): LiquidGlassPalette, ComfyReelPopoutView, .language, ComfyWebView, .activeViewModel, .body, .comfyPaneActive, .effectiveRootURL (+12 more)

### Community 50 - "os"
Cohesion: 0.04
Nodes (47): main(), run_doctor(), load_model_subfolders(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), _get_git_head() (+39 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.07
Nodes (14): DarwinPTYHandle, .processIdentifier, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed, invalidUTF8Input (+6 more)

### Community 58 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.04
Nodes (31): main(), run_doctor(), run_download(), run_serve_headless(), run_sync_daemons_cmd(), download_model_file(), load_or_save_tokens(), normalize_folder_name() (+23 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.12
Nodes (6): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop, TelemetryAndWatchdogTests

### Community 61 - "AnyView"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemSeparatorStyle, FLXDefaultItemSeparatorStyle, FLXItemSeparatorStyle, FLXItemSeparatorStyleKey

### Community 62 - "FLXAvatarSize"
Cohesion: 0.06
Nodes (31): .body, FLXAvatarBadge, .body, FLXAvatarGroup, .body, FLXAvatarGroupCount, .body, FLXAvatarGroupCountBody (+23 more)

### Community 65 - "String"
Cohesion: 0.08
Nodes (17): String, .batchEntryCount, .isSingleURLValid, ColabSessionRecord, .canReattach, .name, .stopIdentifier, DiscoverySource (+9 more)

### Community 66 - "TestHeadlessAndPreMountDrive"
Cohesion: 0.04
Nodes (15): launch_headless(), TestHeadlessAndPreMountDrive, fake_run(), stop_ssh_tunnel_processes(), build_comfyui_launch_args(), cloudflare_tunnel(), _on_line(), _drain_stream() (+7 more)

### Community 67 - "Equatable"
Cohesion: 0.12
Nodes (13): AppState, bootstrapping, error, .hasRemoteRuntime, idle, .isActiveSession, preFlight, provisioning (+5 more)

### Community 68 - "BootstrapStage"
Cohesion: 0.17
Nodes (11): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+3 more)

### Community 69 - "TelemetrySnapshot"
Cohesion: 0.11
Nodes (16): StopVerificationResult, remainingActive, unverified, verifiedClear, TelemetrySnapshot, .hasActiveQueueWork, .ramUsageRatio, .vramUsageRatio (+8 more)

### Community 71 - "EnvironmentValues"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemDescriptionStyle, FLXDefaultItemDescriptionStyle, FLXItemDescriptionStyle, FLXItemDescriptionStyleKey

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "AppSettings"
Cohesion: 0.09
Nodes (16): SettingsView, .body, .isDrivePathValid, .isFormValid, .isIdleMinutesValid, .isPortValid, .isSessionNameValid, .isTailscaleHostnameValid (+8 more)

### Community 76 - "TelemetryServiceError"
Cohesion: 0.18
Nodes (4): TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload

### Community 77 - "GPUType"
Cohesion: 0.18
Nodes (9): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+1 more)

### Community 78 - "LogConsoleView"
Cohesion: 0.11
Nodes (14): FLXEmptyContent, .body, FLXEmptyHeader, .body, FLXEmptyMedia, FLXEmptyMediaVariant, icon, regular (+6 more)

### Community 79 - "FLXCardStyle.swift"
Cohesion: 0.06
Nodes (32): .body, FLXCardDescription, .body, .body, AnyFLXCardDescriptionStyle, AnyFLXCardStyle, AnyFLXCardTitleStyle, EnvironmentValues (+24 more)

### Community 80 - "ModelDownloaderSheet"
Cohesion: 0.11
Nodes (17): LiquidGlassCanvasBackdrop, .body, .detailSurface, ModelDownloaderSheet, .accentColor, .body, .currentRequest, .headerView (+9 more)

### Community 83 - "AppError"
Cohesion: 0.14
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 84 - "View"
Cohesion: 0.05
Nodes (40): FLXAvatar, FLXAvatarFallback, .body, FLXCardFooter, .body, FLXEmptyDescription, FLXEmptyTitle, FLXItem (+32 more)

### Community 91 - "CodingKeys"
Cohesion: 0.12
Nodes (17): CodingKeys, autoCheckForUpdates, driveDataPath, enableOutputToInputSync, enableTailscaleHybrid, extraArgs, idleStopMinutes, installComfyReel (+9 more)

### Community 92 - "AppController"
Cohesion: 0.11
Nodes (5): AppController, ComfyColabApp, .body, NotifyingIdleWatchdogAdapter, .report

### Community 93 - "comfyColab_Notebook/comfycolab/downloader.py"
Cohesion: 0.21
Nodes (7): download_model_file(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), scan_model_folders(), run_downloader_ui(), on_button_click()

### Community 94 - "PreFlightCommandResult"
Cohesion: 0.18
Nodes (4): AsyncPipeReader, PreFlightCommandResult, ProcessEnvironmentBuilder, SystemPreFlightCommandRunner

### Community 95 - "PreFlightServiceTests"
Cohesion: 0.23
Nodes (4): MockPreFlightCommandRunner, .invocations, RecordedInvocation, PreFlightServiceTests

### Community 96 - ".appendLog"
Cohesion: 0.11
Nodes (7): .googleAccountCard, .accountQuickSwitcherMenuContent, .body, .heroPrimaryActionColumn, .overviewContent, .actionsSection, ColabAuthServicing

### Community 98 - "FLXSecureField"
Cohesion: 0.07
Nodes (21): FLXSecureField, .body, .borderColor, .borderWidth, FLXSecureFieldMetrics, .body, .body, AnyFLXTextFieldGroupStyle (+13 more)

### Community 99 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 100 - "AppReleaseInfo"
Cohesion: 0.23
Nodes (3): AppReleaseInfo, SemanticVersion, .description

### Community 101 - "PTYSignal"
Cohesion: 0.16
Nodes (11): ParsePhase, bootstrapping, driveMount, provisioning, PTYSignal, bootstrapStage, colabAuthRequired, driveAuthPropagated (+3 more)

### Community 106 - "project.yml"
Cohesion: 0.22
Nodes (8): macOS, name, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, settings, targets

### Community 107 - "ComfyColab"
Cohesion: 0.25
Nodes (8): dependencies, platform, settings, sources, type, embed, excludes, ComfyColab

### Community 110 - "ComfyColabCore"
Cohesion: 0.29
Nodes (7): platform, settings, sources, type, sources, path, ComfyColabCore

### Community 111 - "AnyFLXFormFieldDescriptionStyle"
Cohesion: 0.19
Nodes (7): .body, AnyFLXFormFieldDescriptionStyle, FLXDefaultFormFieldDescriptionStyle, FLXFormFieldDescriptionStyle, FLXFormFieldStyleConfiguration, Content, .body

### Community 112 - "AnyFLXFormFieldStyle"
Cohesion: 0.21
Nodes (6): .body, AnyFLXFormFieldStyle, FLXDefaultFormFieldStyle, FLXDefaultFormFieldStyleBody, .body, FLXFormFieldStyle

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

### Community 122 - "FLXButtonStyleBody"
Cohesion: 0.06
Nodes (23): .body, FLXButtonVariant, ghost, link, outline, primary, secondary, AnyFLXButtonStyle (+15 more)

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.08
Nodes (20): .body, FLXBadgeVariant, destructive, outline, primary, secondary, AnyFLXBadgeStyle, EnvironmentValues (+12 more)

### Community 131 - "Configuration"
Cohesion: 0.33
Nodes (4): .body, AnyFLXFormFieldErrorStyle, FLXDefaultFormFieldErrorStyle, FLXFormFieldErrorStyle

### Community 132 - "FLXTheme"
Cohesion: 0.24
Nodes (5): FLXTheme, EnvironmentValues, .flxTheme, FLXThemeKey, View

### Community 133 - "comfyColab_Notebook/comfycolab/sync_daemon.py"
Cohesion: 0.11
Nodes (12): create_compact_nodes_backup(), _iter_backup_files(), start_comfyreel_sqlite_sync_daemon(), _sync_worker(), start_custom_nodes_backup_daemon(), _sync_worker(), start_output_to_input_sync_daemon(), _sync_worker() (+4 more)

### Community 135 - "AppUpdateError"
Cohesion: 0.16
Nodes (11): .footerView, AppUpdateError, checksumMismatch, installFailed, invalidBundle, invalidResponse, network, noCompatibleAsset (+3 more)

### Community 298 - "AnyFLXItemMediaStyle"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemMediaStyle, FLXDefaultItemMediaStyle, FLXItemMediaStyle, FLXItemMediaStyleKey

### Community 299 - "FLXProgressViewVariant"
Cohesion: 0.13
Nodes (12): .body, AnyFLXProgressViewStyle, EnvironmentValues, .flxProgressViewStyleOverride, FLXProgressViewMetrics, FLXProgressViewStyle, FLXProgressViewStyleBody, .body (+4 more)

### Community 301 - "AnyFLXCollapsibleStyle"
Cohesion: 0.09
Nodes (13): FLXCollapsible, .body, .isExpanded, AnyFLXCollapsibleStyle, EnvironmentValues, .flxCollapsibleStyleOverride, FLXCollapsibleMetrics, FLXCollapsibleStyle (+5 more)

### Community 304 - "AnyFLXFieldLabelStyle"
Cohesion: 0.11
Nodes (13): .body, FLXFieldLabelOrientation, horizontal, vertical, AnyFLXFieldLabelStyle, EnvironmentValues, .flxFieldLabelStyleOverride, FLXFieldLabelStyle (+5 more)

### Community 305 - "AuthPromptSheet"
Cohesion: 0.07
Nodes (22): FLXSecureTextFieldGroup, FLXTextFieldGroup, FLXTextFieldGroupAddon, .body, AuthPromptPresentation, colabOAuth, driveMount, .id (+14 more)

### Community 306 - "FLXSkeletonStyle.swift"
Cohesion: 0.13
Nodes (13): .body, AnyFLXSkeletonStyle, EnvironmentValues, .flxSkeletonStyle, FLXDefaultSkeletonStyle, FLXDefaultSkeletonStyleBody, .body, .opacity (+5 more)

### Community 307 - "FLXTypography"
Cohesion: 0.06
Nodes (25): .body, AnyFLXToggleStyle, EnvironmentValues, .flxToggleStyleOverride, FLXToggleStyle, FLXToggleStyleOverrideKey, FLXToggleStyleBody, .body (+17 more)

### Community 308 - ".raceTunnelReadinessOrExit"
Cohesion: 0.16
Nodes (6): ReadinessProbeGate, TaskBag, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator

### Community 309 - "FLXTextEditor"
Cohesion: 0.12
Nodes (12): FLXTextEditor, .baseHeight, .body, .borderColor, .borderWidth, .height, FLXTextEditorMetrics, .textVerticalInset (+4 more)

### Community 310 - "SwiftUI"
Cohesion: 0.10
Nodes (14): AppKit, Combine, UnlistedAssignmentsCallout, .body, View, MenuBarView, .body, .language (+6 more)

### Community 311 - "get_colab_secret"
Cohesion: 0.29
Nodes (4): get_colab_secret(), _get_tokens_path(), resolve_ssh_keys(), resolve_tailscale_auth_key()

### Community 312 - "CodingKeys"
Cohesion: 0.13
Nodes (15): GitHubReleasePayload, Asset, CodingKeys, browserDownloadURL, name, size, CodingKeys, assets (+7 more)

### Community 313 - "FLXTheme"
Cohesion: 0.20
Nodes (8): FLXTheme, FLXRadiusScale, .full, .lg, .md, .sm, .xl, .xxl

### Community 314 - "FLXDefaultItemMediaStyleBody"
Cohesion: 0.29
Nodes (6): FLXDefaultItemMediaStyleBody, .body, .mediaDiameter, FLXItemMediaStyleConfiguration, Content, .body

### Community 315 - "Equatable"
Cohesion: 0.22
Nodes (7): DownloadBannerState, downloading, failed, saved, DrivePromptKind, pasteCode, pressEnter

### Community 316 - "FLXItemStyle.swift"
Cohesion: 0.25
Nodes (7): FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding, FLXItemMetrics, FLXItemStyleConfiguration

### Community 317 - "View"
Cohesion: 0.23
Nodes (10): FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyleBody, .body, FLXDefaultItemTitleStyleBody, .body, FLXItemDescriptionStyleConfiguration, FLXItemSeparatorStyleConfiguration (+2 more)

### Community 318 - "CodingKeys"
Cohesion: 0.29
Nodes (7): CodingKeys, endpoint, gpu, id, isOrphaned, source, status

### Community 322 - "restore_custom_nodes_backup"
Cohesion: 0.33
Nodes (4): _get_preferred_backup_path(), restore_custom_nodes_backup(), _safe_extract_tar_stream(), _supports_zstd()

### Community 323 - "AnyFLXItemStyle"
Cohesion: 0.24
Nodes (5): .body, AnyFLXItemStyle, FLXDefaultItemStyle, FLXItemStyle, FLXItemStyleKey

### Community 324 - "Coordinator"
Cohesion: 0.05
Nodes (7): ComfyHostingWKWebView, .acceptsFirstResponder, .comfyReelURL, Coordinator, .activeURL, WebViewNavigationHelper, WebViewPolicyTests

### Community 326 - "AnyFLXItemTitleStyle"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemTitleStyle, FLXDefaultItemTitleStyle, FLXItemTitleStyle, FLXItemTitleStyleKey

### Community 327 - "Hashable"
Cohesion: 0.29
Nodes (5): WebViewNavigationDecision, allow, cancel, download, openExternally

### Community 330 - "CoreGraphics"
Cohesion: 0.25
Nodes (3): FLXBorderWidth, FLXSpacing, CoreGraphics

### Community 334 - "FLXTextField"
Cohesion: 0.21
Nodes (5): FLXTextField, .body, .borderColor, .borderWidth, FLXTextFieldMetrics

### Community 340 - "ModelDownloadError"
Cohesion: 0.15
Nodes (11): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady (+3 more)

### Community 360 - "EnvironmentValues"
Cohesion: 0.33
Nodes (6): EnvironmentValues, .flxItemDescriptionStyle, .flxItemMediaStyle, .flxItemSeparatorStyle, .flxItemStyle, .flxItemTitleStyle

### Community 361 - "MockTelemetryHTTPFetcher"
Cohesion: 0.24
Nodes (3): TelemetryHTTPResponse, MockTelemetryHTTPFetcher, .requestedURLs

### Community 367 - "AppUpdateState"
Cohesion: 0.20
Nodes (9): AppUpdateState, available, checking, downloading, failed, idle, installing, openedInstaller (+1 more)

### Community 368 - "AppUpdateService.swift"
Cohesion: 0.29
Nodes (4): AppUpdateInstallOutcome, openedDMG, willRelaunch, TrustedRedirectSessionDelegate

### Community 369 - "get_colab_secret"
Cohesion: 0.29
Nodes (4): get_colab_secret(), _get_tokens_path(), resolve_ssh_keys(), resolve_tailscale_auth_key()

### Community 375 - "EnvironmentValues"
Cohesion: 0.50
Nodes (4): EnvironmentValues, .flxFormFieldDescriptionStyle, .flxFormFieldErrorStyle, .flxFormFieldStyle

## Knowledge Gaps
- **774 isolated node(s):** `externalBrowser`, `embeddedWebView`, `vi`, `en`, `.displayName` (+769 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 1700 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **287 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `String` connect `String` to `MockTunnelFactory`, `AppUpdateError`, `MockPTYHandle`, `InMemoryTailscaleAuthKeyStore`, `PTYOutputParser`, `AccountSetupView`, `DashboardView`, `.init`, `AppLanguage`, `UpdateSheet`, `.text`, `.establishTunnelAndBootstrap`, `MockTunnelFactory`, `MockAccountVault`, `View`, `ColabSessionRecord`, `ComfyWebViewModel`, `AuthPromptSheet`, `.raceTunnelReadinessOrExit`, `FLXTextEditor`, `PTYSessionState`, `CodingKeys`, `Equatable`, `CodingKeys`, `Coordinator`, `TelemetrySnapshot`, `AppStrings`, `AppSettings`, `FLXTextField`, `LogConsoleView`, `ModelDownloaderSheet`, `View`, `ModelDownloadError`, `CodingKeys`, `AppController`, `.appendLog`, `FLXSecureField`, `AppReleaseInfo`, `PTYSignal`, `AppUpdateState`, `AppUpdateService`, `FLXButtonStyleBody`, `MockPTYHandle`?**
  _High betweenness centrality (0.144) - this node is a cross-community bridge._
- **Are the 43 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 43 INFERRED edges - model-reasoned connections that need verification._
- **What connects `externalBrowser`, `embeddedWebView`, `vi` to the rest of the system?**
  _774 weakly-connected nodes found - possible missing edges._
- **Should `SavedColabAccount` be split into smaller, more focused modules?**
  _Cohesion score 0.09433962264150944 - nodes in this community are weakly interconnected._
- **Why does `AppStringKey` connect `AppStringKey` to `.text`, `BootstrapStage`, `MockAccountVault`, `AppStrings`, `AppLanguage`?**
  _High betweenness centrality (0.134) - this node is a cross-community bridge._
- **Should `json` be split into smaller, more focused modules?**
  _Cohesion score 0.08333333333333333 - nodes in this community are weakly interconnected._
- **Why does `BootstrapStage` connect `BootstrapStage` to `String`, `.establishTunnelAndBootstrap`, `Equatable`, `AppStringKey`, `MockAccountVault`, `Hashable`, `PTYSignal`, `GPUType`, `AppLanguage`, `Equatable`?**
  _High betweenness centrality (0.085) - this node is a cross-community bridge._