# Graph Report - ComfyColab  (2026-12-24)

## Corpus Check
- 177 files · ~185,449 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 4527 nodes · 10070 edges · 409 communities (118 shown, 291 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 1106 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `c67b3aac`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- json
- MockTunnelFactory
- DriveExplorerView
- ComfyColab_App/comfycolab/ssh_tunnel.py
- AppStringKey
- steps
- DriveFileService
- ComfyColab_App/comfycolab/custom_nodes.py
- PreFlightService
- InMemoryTailscaleAuthKeyStore
- PTYOutputParser
- ComfyColab_App/tests/test_comfycolab.py
- comfyColab_Notebook/comfycolab/ssh_tunnel.py
- common.sh
- .telemetryStripBody
- steps
- shutil
- subprocess
- DashboardView
- .init
- BootProfile
- ComfyColab_App/comfycolab/__init__.py
- .text
- FLXEmptyStyle.swift
- .text
- .establishTunnelAndBootstrap
- StorageHealthSnapshot
- Sendable
- AppDelegate
- View
- AccountSetupView
- TestDownloaderAndCuda
- FLXFormFieldStyle.swift
- ColabAuthService
- ComfyWebView
- os
- PTYSessionState
- ComfyColab_App/comfycolab/downloader.py
- IdleWatchdog
- AnyView
- AnyFLXAvatarStyle
- String
- TestHeadlessAndPreMountDrive
- Equatable
- check_secrets.py
- TelemetrySnapshot
- EnvironmentValues
- base
- AppSettings
- Package.swift
- OptimizationAdvisorCard
- GPUType
- .savedAccountsCard
- FLXCardStyle.swift
- ModelDownloaderSheet
- markdown_sections.py
- View
- CodingKeys
- AppController
- SavedColabAccount
- AnyFLXButtonStyle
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
- CodingKeys
- TestConfigAndNotebooks
- TestStorageAndSymlinks
- AppUpdateService
- remote_bootstrap.sh
- FLXButtonStyleBody
- build_dmg.sh
- build_app.sh
- ColabSessionRecord
- comfycolab
- comfycolab
- AnyFLXBadgeStyle
- ComfyWebViewModel
- FLXButtonVariant
- comfyColab_Notebook/comfycolab/sync_daemon.py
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
- FLXDefaultAvatarStyleBody
- TelemetryTaskHolder
- WebViewNavigationDecision
- BootStageTiming
- AnyFLXItemStyle
- WebViewNavigationHelper
- AnyFLXItemTitleStyle
- TestDownloaderAndCuda
- AppStrings
- CoreGraphics
- MockTelemetryHTTPFetcher
- LoRATrainingObjective
- FLXToggleStyleBody
- FLXTextField
- AppState
- LogConsoleView
- FLXOpacity
- ModelDownloadError
- EnvironmentValues
- CodingKeys
- AppUpdateState
- AppUpdateService.swift
- .horizontalPadding
- CodingKey
- TestPatchesSecurityAndIdempotency
- FLXCardDescription
- TestSecretScanner
- GitHubReleasePayload
- MenuBarView

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 407 edges
2. `ColabOrchestrator` - 190 edges
3. `AppLanguage` - 68 edges
4. `MockTunnelFactory` - 48 edges
5. `FLXButton` - 47 edges
6. `AppController` - 46 edges
7. `DriveExplorerView` - 45 edges
8. `FLXComfyCardStyle` - 44 edges
9. `TelemetrySnapshot` - 44 edges
10. `DriveFileService` - 42 edges

## Surprising Connections (you probably didn't know these)
- `testSemanticVersionParsingAndComparison()` --calls--> `SemanticVersion`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Tests/ComfyColabCoreTests/AppUpdateServiceTests.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Services/AppUpdateService.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.detailSurface` --calls--> `ComfyWebView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyWebView.swift
- `.webSurface` --calls--> `FLXProgressView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyWebView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/DesignSystem/Components/FLXProgressView/FLXProgressView.swift
- `.webSurface` --calls--> `ComfyWKWebViewRepresentable`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyWebView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyHostingWKWebView.swift

## Import Cycles
- None detected.

## Communities (409 total, 291 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.15
Nodes (8): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting, KeychainColabAccountVault

### Community 1 - "json"
Cohesion: 0.06
Nodes (26): main(), run_cleanup(), run_doctor(), run_drive_fs(), run_serve_headless(), run_serve_training(), run_sync_daemons_cmd(), load_model_subfolders() (+18 more)

### Community 2 - "MockTunnelFactory"
Cohesion: 0.05
Nodes (28): AsyncSessionDiscovery, ColabOrchestratorTests, CountingSessionDiscovery, .discoverCallCount, InlineIdleWatchdog, InlineTelemetryMonitor, LockedRecorder, .events (+20 more)

### Community 3 - "DriveExplorerView"
Cohesion: 0.11
Nodes (9): DriveExplorerView, .actionButtonGroup, .activeTargetDirectory, .body, .inspectorPane, .treePane, DriveNode, .id (+1 more)

### Community 4 - "ComfyColab_App/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (23): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+15 more)

### Community 5 - "AppStringKey"
Cohesion: 0.00
Nodes (401): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+393 more)

### Community 6 - "steps"
Cohesion: 0.09
Nodes (27): jobs, secret-scan, verify-python, verify-swift, python-version, version-dir, name, on (+19 more)

### Community 7 - "DriveFileService"
Cohesion: 0.15
Nodes (10): .connectedExplorer, DriveFileError, cancelled, commandFailed, .errorDescription, invalidPath, invalidPayload, notConnected (+2 more)

### Community 8 - "ComfyColab_App/comfycolab/custom_nodes.py"
Cohesion: 0.04
Nodes (37): _compute_requirements_stamp(), create_compact_nodes_backup(), _discover_extra_user_nodes(), export_custom_nodes_manifest(), filter_safe_requirements(), _get_git_remote_url(), _get_preferred_backup_path(), install_custom_nodes_requirements() (+29 more)

### Community 10 - "PreFlightService"
Cohesion: 0.08
Nodes (15): AsyncPipeReader, PreFlightCommandResult, PreFlightCommandRunning, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL (+7 more)

### Community 11 - "InMemoryTailscaleAuthKeyStore"
Cohesion: 0.08
Nodes (11): GPUType, .vramSpecBadge, String, .emailInitials, InMemoryTailscaleAuthKeyStore, KeychainTailscaleAuthKeyStore, TailscaleAuthKeyStoring, TailscaleSecretStoreError (+3 more)

### Community 14 - "PTYOutputParser"
Cohesion: 0.06
Nodes (16): ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYSignal, bootstrapStage, colabAuthRequired (+8 more)

### Community 15 - "ComfyColab_App/tests/test_comfycolab.py"
Cohesion: 0.08
Nodes (18): classify_entry_kind(), delete_entry(), _disk_stats(), DriveFSError, is_protected_rel_path(), list_directory(), make_directory(), move_entry() (+10 more)

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.08
Nodes (21): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+13 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - ".telemetryStripBody"
Cohesion: 0.15
Nodes (6): .compactLabel, LiquidGlassFormatters, .quickJumpBar, TelemetryStripCard, .body, .computeUnitsTile

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "shutil"
Cohesion: 0.08
Nodes (18): build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key(), _sync_remote_outputs_loop() (+10 more)

### Community 21 - "subprocess"
Cohesion: 0.06
Nodes (29): ensure_pixaroma_latest(), _fetch_default_head(), _get_git_head(), install_comfyreel_if_enabled(), install_or_update_node(), _resolve_remote_head(), _restore_git_tracking_and_pull(), enable_tcmalloc() (+21 more)

### Community 23 - "DashboardView"
Cohesion: 0.10
Nodes (15): DashboardView, .activeReconnectAttempt, .body, .canShowTelemetry, .dashboardToolbarContent, .isAccountSwapBlocked, .isPreFlightReady, .isSessionBusy (+7 more)

### Community 24 - ".init"
Cohesion: 0.13
Nodes (10): BrowserOpening, ColabSessionDiscovery, CommandTimeoutError, timedOut, CommandTimeoutExecutor, LocalHealthProbing, OnceContinuationGate, SessionDiscovering (+2 more)

### Community 26 - "BootProfile"
Cohesion: 0.05
Nodes (39): DashboardSection, account, drive, .id, logs, overview, .symbolName, workspace (+31 more)

### Community 27 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.04
Nodes (44): clone_or_update_comfyui(), ensure_transformers_compatibility(), filter_torch_requirements(), _get_gpu_compute_capability(), get_pytorch_cuda_index_url(), install_comfyui_requirements(), install_system_dependencies(), mount_google_drive() (+36 more)

### Community 29 - ".text"
Cohesion: 0.07
Nodes (28): LiquidGlassPalette, .workspaceModeSwitcher, .toolbarPrimaryActions, .batchSelectionBar, .body, PhoneVCamQRSheet, .body, .footerActions (+20 more)

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 32 - ".text"
Cohesion: 0.09
Nodes (41): FLXBadge, FLXButton, FLXCard, FLXCardContent, .body, FLXCardHeader, .body, FLXCardTitle (+33 more)

### Community 36 - "StorageHealthSnapshot"
Cohesion: 0.11
Nodes (16): OptimizationAdvisor, OptimizationHint, OptimizationHintSeverity, info, tip, warning, OptimizationQuickAction, applyBootProfile (+8 more)

### Community 37 - "Sendable"
Cohesion: 0.15
Nodes (3): TrainingMockPTYHandle, TrainingMockPTYRunner, .spawnedCommands

### Community 41 - "View"
Cohesion: 0.16
Nodes (8): Color, BrandAvatarIconView, .body, FLXComfyCardStyleBody, .body, LiquidGlassChromeModifier, LiquidGlassPillModifier, View

### Community 43 - "AccountSetupView"
Cohesion: 0.09
Nodes (18): FLXItemSeparator, FLXSkeleton, .body, AccountSetupView, .activeSessionsCard, .authDetailBody, .authTintColor, .body (+10 more)

### Community 45 - "FLXFormFieldStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXFormFieldDescriptionStyle, AnyFLXFormFieldErrorStyle, AnyFLXFormFieldStyle, EnvironmentValues, .flxFormFieldDescriptionStyle (+23 more)

### Community 46 - "ColabAuthService"
Cohesion: 0.07
Nodes (22): ColabAuthError, .errorDescription, signOutFailed, ColabAuthService, ColabAuthServicing, ColabAuthStatus, checking, .email (+14 more)

### Community 47 - "ComfyWebView"
Cohesion: 0.12
Nodes (11): FLXCardFooter, .body, ComfyWebView, .activeViewModel, .body, .comfyPaneActive, .effectiveRootURL, .glassToolbar (+3 more)

### Community 50 - "os"
Cohesion: 0.03
Nodes (59): main(), run_doctor(), load_model_subfolders(), _compute_requirements_stamp(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head() (+51 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.08
Nodes (14): DarwinPTYHandle, .processIdentifier, PTYHandleProtocol, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed (+6 more)

### Community 58 - "ComfyColab_App/comfycolab/downloader.py"
Cohesion: 0.07
Nodes (20): run_download(), download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders() (+12 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.16
Nodes (5): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop

### Community 61 - "AnyView"
Cohesion: 0.21
Nodes (6): .body, AnyFLXItemSeparatorStyle, FLXDefaultItemSeparatorStyle, FLXItemSeparatorStyle, Content, .body

### Community 62 - "AnyFLXAvatarStyle"
Cohesion: 0.19
Nodes (8): .body, AnyFLXAvatarStyle, EnvironmentValues, .flxAvatarStyle, FLXAvatarStyle, FLXAvatarStyleKey, FLXDefaultAvatarStyle, View

### Community 65 - "String"
Cohesion: 0.07
Nodes (8): ModelDownloadRequest, .isValid, PortProbing, SocketPortProbe, SSHCommandBuilder, MockPortProbe, SSHCommandBuilderTests, Darwin

### Community 66 - "TestHeadlessAndPreMountDrive"
Cohesion: 0.05
Nodes (3): TestHeadlessAndPreMountDrive, TestRequirementFiltersPixaromaAndBackup, fake_run()

### Community 67 - "Equatable"
Cohesion: 0.06
Nodes (28): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+20 more)

### Community 68 - "check_secrets.py"
Cohesion: 0.14
Nodes (14): Finding, format_findings(), _git_output(), _is_allowed_test_placeholder(), is_forbidden_filename(), _is_test_path(), main(), mask_secret() (+6 more)

### Community 69 - "TelemetrySnapshot"
Cohesion: 0.08
Nodes (28): DiscoverySource, cli, sessionsJson, StopVerificationResult, remainingActive, unverified, verifiedClear, TelemetrySnapshot (+20 more)

### Community 71 - "EnvironmentValues"
Cohesion: 0.24
Nodes (4): .body, AnyFLXItemDescriptionStyle, FLXDefaultItemDescriptionStyle, FLXItemDescriptionStyle

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "AppSettings"
Cohesion: 0.10
Nodes (14): .languageSwitchPill, SettingsView, .body, .isDrivePathValid, .isFormValid, .isIdleMinutesValid, .isPortValid, .isSessionNameValid (+6 more)

### Community 76 - "OptimizationAdvisorCard"
Cohesion: 0.09
Nodes (10): .overviewContent, GPUConfigCard, OptimizationAdvisorCard, .body, ProgressTrackerCard, .body, ReattachBannerCard, RuntimePreferencesCard (+2 more)

### Community 77 - "GPUType"
Cohesion: 0.16
Nodes (10): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+2 more)

### Community 78 - ".savedAccountsCard"
Cohesion: 0.11
Nodes (19): FLXEmpty, FLXEmptyContent, .body, FLXEmptyDescription, FLXEmptyHeader, .body, FLXEmptyMedia, FLXEmptyMediaVariant (+11 more)

### Community 79 - "FLXCardStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXCardDescriptionStyle, AnyFLXCardStyle, AnyFLXCardTitleStyle, EnvironmentValues, .flxCardDescriptionStyle (+23 more)

### Community 80 - "ModelDownloaderSheet"
Cohesion: 0.12
Nodes (14): ModelDownloaderSheet, .accentColor, .batchEntryCount, .currentRequest, .headerView, .isFilenameValid, .isFolderValid, .isFormValid (+6 more)

### Community 83 - "markdown_sections.py"
Cohesion: 0.15
Nodes (8): _anchor(), _link_labels(), _main(), replace_section(), SectionCandidate, SectionDiagnostic, SectionReplacementError, validate_section_selector()

### Community 84 - "View"
Cohesion: 0.08
Nodes (28): FLXItem, FLXItemActions, .body, FLXItemContent, .body, FLXItemDescription, FLXItemFooter, .body (+20 more)

### Community 91 - "CodingKeys"
Cohesion: 0.10
Nodes (20): CodingKeys, autoCheckForUpdates, bootProfile, driveDataPath, enableOutputToInputSync, enableSageAttention, enableTailscaleHybrid, extraArgs (+12 more)

### Community 92 - "AppController"
Cohesion: 0.10
Nodes (4): AppController, ComfyColabApp, NotifyingIdleWatchdogAdapter, .report

### Community 93 - "SavedColabAccount"
Cohesion: 0.19
Nodes (5): SavedAccountStoring, SavedColabAccount, .id, UserDefaultsSavedAccountStore, InMemorySavedAccountStore

### Community 94 - "AnyFLXButtonStyle"
Cohesion: 0.24
Nodes (7): .body, AnyFLXButtonStyle, EnvironmentValues, .flxButtonStyleOverride, FLXButtonStyle, FLXButtonStyleOverrideKey, View

### Community 95 - "Foundation"
Cohesion: 0.09
Nodes (11): Combine, testSemanticVersionParsingAndComparison(), BootStageProfilerTests, DriveFileServiceTests, ModelsAndStateTests, OptimizationAdvisorTests, MockFetcherError, connectionRefused (+3 more)

### Community 96 - "ColabOrchestrator"
Cohesion: 0.08
Nodes (4): .accountQuickSwitcherMenuContent, ColabOrchestrator, .canForceStopRemoteRuntime, .preferredWorkspaceURL

### Community 98 - "FLXSecureField"
Cohesion: 0.07
Nodes (21): FLXSecureField, .body, .borderColor, .borderWidth, FLXSecureFieldMetrics, FLXSecureTextFieldGroup, .body, AnyFLXTextFieldGroupStyle (+13 more)

### Community 99 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 100 - "AppReleaseInfo"
Cohesion: 0.29
Nodes (3): AppReleaseInfo, SemanticVersion, .description

### Community 101 - "LoRAModelFamily"
Cohesion: 0.07
Nodes (27): LoRAModality, audioMusic, .id, image, video, LoRAModelFamily, aceStep15, aceStep15XL (+19 more)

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
Cohesion: 0.07
Nodes (23): ControlMasterCommandResult, .stderrString, .stdoutString, ControlMasterError, cancelled, controlSocketUnavailable, .errorDescription, ioFailed (+15 more)

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

### Community 116 - "FLXAvatarSize"
Cohesion: 0.16
Nodes (13): FLXAvatarBadge, .body, FLXAvatarGroupCount, .body, FLXAvatarGroupCountBody, .body, FLXAvatarSize, .badgeDiameter (+5 more)

### Community 117 - "CodingKeys"
Cohesion: 0.22
Nodes (9): CodingKeys, autoStopOnComplete, datasetRelativePath, engine, modelFamily, objective, persistHuggingFaceCache, postCompleteGraceMinutes (+1 more)

### Community 121 - "remote_bootstrap.sh"
Cohesion: 0.53
Nodes (4): detect_active_session_engine(), detect_active_session_mode(), server_healthy(), remote_bootstrap.sh script

### Community 122 - "FLXButtonStyleBody"
Cohesion: 0.18
Nodes (8): FLXButtonStyleBody, .backgroundColor, .borderColor, .foregroundColor, .isDestructive, .primaryBackground, .secondaryBackground, .variantForeground

### Community 125 - "ColabSessionRecord"
Cohesion: 0.13
Nodes (8): ColabSessionRecord, .canReattach, .name, .stopIdentifier, TrainingMockBrowserOpener, TrainingMockHealthProbe, TrainingMockPortProber, TrainingMockSessionDiscovery

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.08
Nodes (20): .body, FLXBadgeVariant, destructive, outline, primary, secondary, AnyFLXBadgeStyle, EnvironmentValues (+12 more)

### Community 131 - "ComfyWebViewModel"
Cohesion: 0.10
Nodes (6): ComfyWebViewModel, DownloadBannerState, downloading, failed, saved, .zoomPercentageText

### Community 132 - "FLXButtonVariant"
Cohesion: 0.25
Nodes (6): FLXButtonVariant, ghost, link, outline, primary, secondary

### Community 133 - "comfyColab_Notebook/comfycolab/sync_daemon.py"
Cohesion: 0.15
Nodes (10): start_comfyreel_sqlite_sync_daemon(), _sync_worker(), start_custom_nodes_backup_daemon(), _sync_worker(), start_output_to_input_sync_daemon(), _sync_worker(), _stop_existing_event(), stop_sync_daemons() (+2 more)

### Community 134 - "TelemetryService"
Cohesion: 0.13
Nodes (8): TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryService, TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload, URLSessionTelemetryFetcher

### Community 135 - "AppUpdateError"
Cohesion: 0.20
Nodes (10): AppUpdateError, checksumMismatch, installFailed, invalidBundle, invalidResponse, network, noCompatibleAsset, noPublishedRelease (+2 more)

### Community 136 - "LiveDownloadDelegate"
Cohesion: 0.24
Nodes (3): LiveDownloadDelegate, LockedErrorBox, .value

### Community 298 - "AnyFLXItemMediaStyle"
Cohesion: 0.29
Nodes (4): .body, AnyFLXItemMediaStyle, FLXDefaultItemMediaStyle, FLXItemMediaStyle

### Community 299 - "FLXProgressViewVariant"
Cohesion: 0.09
Nodes (16): .body, FLXProgressViewVariant, destructive, primary, secondary, AnyFLXProgressViewStyle, EnvironmentValues, .flxProgressViewStyleOverride (+8 more)

### Community 300 - "AnyFLXToggleStyle"
Cohesion: 0.18
Nodes (7): .body, AnyFLXToggleStyle, EnvironmentValues, .flxToggleStyleOverride, FLXToggleStyle, FLXToggleStyleOverrideKey, View

### Community 301 - "AnyFLXCollapsibleStyle"
Cohesion: 0.09
Nodes (13): FLXCollapsible, .body, .isExpanded, AnyFLXCollapsibleStyle, EnvironmentValues, .flxCollapsibleStyleOverride, FLXCollapsibleMetrics, FLXCollapsibleStyle (+5 more)

### Community 304 - "AnyFLXFieldLabelStyle"
Cohesion: 0.11
Nodes (13): .body, FLXFieldLabelOrientation, horizontal, vertical, AnyFLXFieldLabelStyle, EnvironmentValues, .flxFieldLabelStyleOverride, FLXFieldLabelStyle (+5 more)

### Community 305 - "AuthPromptSheet"
Cohesion: 0.06
Nodes (27): FLXProgressView, LiquidGlassContainer, .body, .authStatusBadge, AuthPromptPresentation, colabOAuth, driveMount, .id (+19 more)

### Community 306 - "FLXSkeletonStyle.swift"
Cohesion: 0.13
Nodes (12): AnyFLXSkeletonStyle, EnvironmentValues, .flxSkeletonStyle, FLXDefaultSkeletonStyle, FLXDefaultSkeletonStyleBody, .body, .opacity, FLXSkeletonMetrics (+4 more)

### Community 307 - "FLXTypography"
Cohesion: 0.11
Nodes (16): FLXFontModifier, FLXTypography, body, callout, caption, caption2, footnote, headline (+8 more)

### Community 308 - ".raceTunnelReadinessOrExit"
Cohesion: 0.10
Nodes (7): IdleWatchdogMonitoring, TaskBag, TelemetryMonitoring, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator

### Community 309 - "FLXTextEditor"
Cohesion: 0.12
Nodes (12): FLXTextEditor, .baseHeight, .body, .borderColor, .borderWidth, .height, FLXTextEditorMetrics, .textVerticalInset (+4 more)

### Community 310 - "SwiftUI"
Cohesion: 0.12
Nodes (10): AppKit, FlowActionRow, .body, ComfyColabCore, CoreImage, CoreImage.CIFilterBuiltins, SwiftUI, UniformTypeIdentifiers (+2 more)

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
Cohesion: 0.08
Nodes (25): DriveDiskStats, DriveEntryKind, archive, audio, folder, image, model, other (+17 more)

### Community 316 - "FLXItemStyle.swift"
Cohesion: 0.19
Nodes (12): FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding, FLXItemDescriptionStyleKey, FLXItemMediaStyleKey, FLXItemMetrics (+4 more)

### Community 317 - "View"
Cohesion: 0.19
Nodes (10): FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyleBody, .body, FLXDefaultItemTitleStyleBody, .body, FLXItemDescriptionStyleConfiguration, FLXItemSeparatorStyleConfiguration (+2 more)

### Community 318 - "FLXDefaultAvatarStyleBody"
Cohesion: 0.33
Nodes (5): FLXAvatarStyleConfiguration, Content, .body, FLXDefaultAvatarStyleBody, .body

### Community 321 - "WebViewNavigationDecision"
Cohesion: 0.33
Nodes (5): WebViewNavigationDecision, allow, cancel, download, openExternally

### Community 322 - "BootStageTiming"
Cohesion: 0.12
Nodes (17): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+9 more)

### Community 323 - "AnyFLXItemStyle"
Cohesion: 0.27
Nodes (4): .body, AnyFLXItemStyle, FLXDefaultItemStyle, FLXItemStyle

### Community 324 - "WebViewNavigationHelper"
Cohesion: 0.15
Nodes (4): .comfyReelURL, .activeURL, WebViewNavigationHelper, WebViewPolicyTests

### Community 326 - "AnyFLXItemTitleStyle"
Cohesion: 0.28
Nodes (4): .body, AnyFLXItemTitleStyle, FLXDefaultItemTitleStyle, FLXItemTitleStyle

### Community 330 - "CoreGraphics"
Cohesion: 0.25
Nodes (3): FLXBorderWidth, FLXSpacing, CoreGraphics

### Community 331 - "MockTelemetryHTTPFetcher"
Cohesion: 0.18
Nodes (3): MockTelemetryHTTPFetcher, .requestedURLs, TelemetryAndWatchdogTests

### Community 332 - "LoRATrainingObjective"
Cohesion: 0.07
Nodes (26): LoRATrainingConfig, LoRATrainingEngine, aiToolkit, .displayName, .id, kohyaSS, LoRATrainingObjective, artStyle (+18 more)

### Community 334 - "FLXTextField"
Cohesion: 0.13
Nodes (10): FLXTextField, .body, .borderColor, .borderWidth, FLXTextFieldMetrics, FLXTextFieldGroup, .body, FLXTextFieldGroupAddon (+2 more)

### Community 335 - "AppState"
Cohesion: 0.40
Nodes (4): AppState, .accentColor, .macroStageIndex, .symbolName

### Community 336 - "LogConsoleView"
Cohesion: 0.18
Nodes (9): LogConsoleView, .body, .filteredEntries, .language, LogFilterLevel, all, errors, .id (+1 more)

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

### Community 375 - "CodingKey"
Cohesion: 0.04
Nodes (45): CodingKeys, driveFreeBytes, driveTotalBytes, nvmeFreeBytes, nvmeTotalBytes, CodingKeys, isDir, isProtected (+37 more)

### Community 394 - "MenuBarView"
Cohesion: 0.08
Nodes (19): .body, MenuBarStatusLabel, .body, .iconName, FLXAvatar, FLXAvatarFallback, .body, FLXAvatarGroup (+11 more)

## Knowledge Gaps
- **1026 isolated node(s):** `.activeViewModel`, `.comfyPaneActive`, `.reelPaneActive`, `.isTailscaleRouteActive`, `.effectiveRootURL` (+1021 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 2066 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **291 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `String` connect `InMemoryTailscaleAuthKeyStore` to `MockTunnelFactory`, `ComfyWebViewModel`, `DriveExplorerView`, `GitHubReleasePayload`, `TelemetryService`, `DriveFileService`, `AppUpdateError`, `MenuBarView`, `PTYOutputParser`, `.telemetryStripBody`, `.init`, `BootProfile`, `.text`, `.text`, `.establishTunnelAndBootstrap`, `StorageHealthSnapshot`, `Sendable`, `View`, `AccountSetupView`, `ComfyWebView`, `AuthPromptSheet`, `.raceTunnelReadinessOrExit`, `FLXTextEditor`, `PTYSessionState`, `.webView`, `CodingKeys`, `Equatable`, `String`, `BootStageTiming`, `Equatable`, `WebViewNavigationHelper`, `TelemetrySnapshot`, `AppStrings`, `AppSettings`, `OptimizationAdvisorCard`, `GPUType`, `FLXTextField`, `AppState`, `LogConsoleView`, `ModelDownloaderSheet`, `LoRATrainingObjective`, `View`, `ModelDownloadError`, `CodingKeys`, `AppController`, `ColabOrchestrator`, `FLXSecureField`, `AppReleaseInfo`, `LoRAModelFamily`, `CodingKeys`, `Coordinator`, `AppUpdateState`, `.run`, `CodingKeys`, `CodingKey`, `AppUpdateService`, `ColabSessionRecord`?**
  _High betweenness centrality (0.145) - this node is a cross-community bridge._
- **Are the 46 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 46 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.activeViewModel`, `.comfyPaneActive`, `.reelPaneActive` to the rest of the system?**
  _1026 weakly-connected nodes found - possible missing edges._
- **Should `SavedColabAccount` be split into smaller, more focused modules?**
  _Cohesion score 0.14793741109530584 - nodes in this community are weakly interconnected._
- **Why does `AppStringKey` connect `AppStringKey` to `BootStageTiming`, `Sendable`, `AppStrings`, `BootProfile`, `.text`?**
  _High betweenness centrality (0.122) - this node is a cross-community bridge._
- **Should `json` be split into smaller, more focused modules?**
  _Cohesion score 0.06271186440677966 - nodes in this community are weakly interconnected._
- **Why does `SwiftUI` connect `SwiftUI` to `AnyFLXBadgeStyle`, `FLXButtonVariant`, `MenuBarView`, `FLXEmptyStyle.swift`, `.text`, `View`, `FLXProgressViewVariant`, `AccountSetupView`, `AnyFLXCollapsibleStyle`, `FLXFormFieldStyle.swift`, `AnyFLXToggleStyle`, `AnyFLXFieldLabelStyle`, `FLXSkeletonStyle.swift`, `FLXTypography`, `FLXTextEditor`, `FLXRadiusScale`, `FLXItemStyle.swift`, `AnyFLXAvatarStyle`, `FLXToggleStyleBody`, `.savedAccountsCard`, `FLXCardStyle.swift`, `FLXTextField`, `View`, `AnyFLXButtonStyle`, `FLXSecureField`?**
  _High betweenness centrality (0.048) - this node is a cross-community bridge._