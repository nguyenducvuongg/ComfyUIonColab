# Graph Report - ComfyColab  (2026-12-24)

## Corpus Check
- 177 files · ~185,972 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 4529 nodes · 10076 edges · 425 communities (114 shown, 311 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 1108 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `a7c417a9`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- .establishTunnelAndBootstrap
- ColabOrchestrator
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
- os
- ComfyColab_App/comfycolab/tunnel.py
- TelemetryService
- .init
- BootProfile
- ComfyColab_App/comfycolab/__init__.py
- DashboardView
- FLXEmptyStyle.swift
- .text
- .startSteadyStateMonitoring
- StorageHealthSnapshot
- Sendable
- comfyColab_Notebook/tests/test_comfycolab.py
- AppDelegate
- View
- .spawn
- LoRATrainingEngine
- FLXFormFieldStyle.swift
- ColabAuthService
- ComfyWebView
- os
- PTYSessionState
- ComfyColab_App/comfycolab/downloader.py
- IdleWatchdog
- AnyView
- AnyFLXAvatarStyle
- SSHCommandBuilder
- TestHeadlessAndPreMountDrive
- Equatable
- check_secrets.py
- TelemetrySnapshot
- EnvironmentValues
- base
- AppSettings
- Package.swift
- AppLanguage
- GPUType
- FLXCardStyle.swift
- ModelDownloaderSheet
- .testReattachSessionRestoresLoRATrainingModeAndDualForward
- View
- CodingKeys
- AppController
- fake_run
- AnyFLXButtonStyle
- Foundation
- .appendLog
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
- TelemetryServiceError
- ComfyColabCoreTests
- ComfyColab_App/tests/test_comfycolab.py
- FLXAvatarSize
- PhoneVCamQRSheet
- TestConfigAndNotebooks
- NotifyingIdleWatchdogAdapter
- .liveInstallDMG
- remote_bootstrap.sh
- FLXButtonStyleBody
- build_dmg.sh
- build_app.sh
- AppError
- comfycolab
- comfycolab
- AnyFLXBadgeStyle
- MockControlMasterExecutor
- FLXButtonVariant
- ComfyColab_App/comfycolab/__init__.py
- BootstrapStage
- AppUpdateError
- AnyFLXItemMediaStyle
- FLXProgressViewVariant
- AnyFLXToggleStyle
- AnyFLXCollapsibleStyle
- AnyFLXFieldLabelStyle
- AuthPromptSheet
- FLXSkeletonStyle.swift
- FLXTypography
- IdleWatchdogMonitoring
- FLXTextEditor
- SwiftUI
- VRAMOptimizationPreset
- DriveEntryKind
- FLXRadiusScale
- FLXDefaultItemMediaStyleBody
- Equatable
- FLXItemStyle.swift
- View
- FLXDefaultAvatarStyleBody
- LiveDownloadDelegate
- ColabSessionRecord
- BootStageTiming
- AnyFLXItemStyle
- WebViewNavigationHelper
- AnyFLXItemTitleStyle
- FLXBadgeVariant
- AppStrings
- FLXCollapsible
- TestConfigAndNotebooks
- LoRATrainingObjective
- FLXToggleStyleBody
- FLXTextField
- FLXFieldLabelOrientation
- LogConsoleView
- FLXOpacity
- TelemetryTaskHolder
- EnvironmentValues
- CodingKeys
- MockTelemetryHTTPFetcher
- AppUpdateState
- AppUpdateService.swift
- .horizontalPadding
- Error
- LockedBytesRecorder
- FLXCardDescription
- TestSecretScanner
- GitHubReleasePayload
- FLXAvatar.swift
- TestDownloaderAndCuda
- TestStorageAndSymlinks
- TestStorageAndSymlinks
- DrivePromptKind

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
10. `FLXCard` - 42 edges

## Surprising Connections (you probably didn't know these)
- `.report` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/AccountSetupView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `testSemanticVersionParsingAndComparison()` --calls--> `SemanticVersion`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Tests/ComfyColabCoreTests/AppUpdateServiceTests.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Services/AppUpdateService.swift
- `.metricsCard` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.body` --calls--> `ComfyReelPopoutView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyReelPopoutView.swift

## Import Cycles
- None detected.

## Communities (425 total, 311 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.09
Nodes (12): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting, KeychainColabAccountVault (+4 more)

### Community 1 - ".establishTunnelAndBootstrap"
Cohesion: 0.18
Nodes (4): SessionKind, comfyUI, loraTraining, ReadinessModeBox

### Community 2 - "ColabOrchestrator"
Cohesion: 0.05
Nodes (33): ColabAuthServicing, ColabOrchestrator, .canForceStopRemoteRuntime, .preferredWorkspaceURL, AsyncSessionDiscovery, ColabOrchestratorTests, CountingSessionDiscovery, .discoverCallCount (+25 more)

### Community 3 - "DriveExplorerView"
Cohesion: 0.12
Nodes (11): DriveExplorerView, .actionButtonGroup, .activeTargetDirectory, .body, .inspectorPane, .quickJumpBar, .statusFooterBar, .treePane (+3 more)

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
Cohesion: 0.06
Nodes (27): _compute_requirements_stamp(), create_compact_nodes_backup(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head() (+19 more)

### Community 10 - "PreFlightService"
Cohesion: 0.08
Nodes (15): AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL (+7 more)

### Community 11 - "InMemoryTailscaleAuthKeyStore"
Cohesion: 0.11
Nodes (10): GPUType, .vramSpecBadge, String, InMemoryTailscaleAuthKeyStore, KeychainTailscaleAuthKeyStore, TailscaleAuthKeyStoring, TailscaleSecretStoreError, .errorDescription (+2 more)

### Community 14 - "PTYOutputParser"
Cohesion: 0.08
Nodes (14): ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYSignal, bootstrapStage, colabAuthRequired (+6 more)

### Community 15 - "ComfyColab_App/tests/test_comfycolab.py"
Cohesion: 0.12
Nodes (17): classify_entry_kind(), delete_entry(), _disk_stats(), DriveFSError, is_protected_rel_path(), list_directory(), make_directory(), move_entry() (+9 more)

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.05
Nodes (32): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+24 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - ".telemetryStripBody"
Cohesion: 0.15
Nodes (6): FLXSkeleton, LiquidGlassFormatters, .authDetailBody, TelemetryStripCard, .body, .computeUnitsTile

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "os"
Cohesion: 0.04
Nodes (42): main(), run_cleanup(), run_doctor(), run_drive_fs(), run_serve_headless(), run_serve_training(), run_sync_daemons_cmd(), load_model_subfolders() (+34 more)

### Community 21 - "ComfyColab_App/comfycolab/tunnel.py"
Cohesion: 0.10
Nodes (15): stop_ssh_tunnel_processes(), build_comfyui_launch_args(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), _launch_detached_server(), run_comfyui() (+7 more)

### Community 24 - ".init"
Cohesion: 0.15
Nodes (10): BrowserOpening, ColabSessionDiscovery, CommandTimeoutError, timedOut, CommandTimeoutExecutor, LocalHealthProbing, SessionDiscovering, URLSessionHealthProbe (+2 more)

### Community 26 - "BootProfile"
Cohesion: 0.18
Nodes (6): BootProfile, balanced, custom, fast, full, .id

### Community 27 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.07
Nodes (20): _is_pid_alive(), _read_pid_file(), _server_alive(), collect_queue_payload(), collect_system_stats(), create_telemetry_server(), do_GET(), _write_json() (+12 more)

### Community 29 - "DashboardView"
Cohesion: 0.08
Nodes (18): FLXAvatarFallback, .body, DashboardView, .activeReconnectAttempt, .body, .canShowTelemetry, .dashboardToolbarContent, .isAccountSwapBlocked (+10 more)

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 32 - ".text"
Cohesion: 0.07
Nodes (68): FLXBadge, FLXButton, FLXCard, FLXCardContent, .body, FLXCardHeader, .body, FLXCardTitle (+60 more)

### Community 34 - ".startSteadyStateMonitoring"
Cohesion: 0.15
Nodes (6): ReadinessProbeGate, TaskBag, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator

### Community 36 - "StorageHealthSnapshot"
Cohesion: 0.07
Nodes (29): OptimizationAdvisor, OptimizationHint, OptimizationHintSeverity, info, tip, warning, OptimizationQuickAction, applyBootProfile (+21 more)

### Community 37 - "Sendable"
Cohesion: 0.16
Nodes (4): PTYRunning, TrainingMockPTYHandle, TrainingMockPTYRunner, .spawnedCommands

### Community 41 - "View"
Cohesion: 0.09
Nodes (16): Color, AppState, .accentColor, .macroStageIndex, .symbolName, BrandAvatarIconView, .body, FLXComfyCardStyleBody (+8 more)

### Community 43 - ".spawn"
Cohesion: 0.18
Nodes (3): PTYProcessRunner, LockedCollector, .text

### Community 44 - "LoRATrainingEngine"
Cohesion: 0.08
Nodes (23): DashboardSection, account, drive, .id, logs, overview, .symbolName, workspace (+15 more)

### Community 45 - "FLXFormFieldStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXFormFieldDescriptionStyle, AnyFLXFormFieldErrorStyle, AnyFLXFormFieldStyle, EnvironmentValues, .flxFormFieldDescriptionStyle (+23 more)

### Community 46 - "ColabAuthService"
Cohesion: 0.07
Nodes (21): ColabAuthError, .errorDescription, signOutFailed, ColabAuthService, ColabAuthStatus, checking, .email, error (+13 more)

### Community 47 - "ComfyWebView"
Cohesion: 0.06
Nodes (24): FLXCardFooter, .body, LiquidGlassPalette, UnlistedAssignmentsCallout, .body, ComfyReelPopoutView, .language, ComfyWebView (+16 more)

### Community 50 - "os"
Cohesion: 0.03
Nodes (66): main(), run_doctor(), load_model_subfolders(), _compute_requirements_stamp(), create_compact_nodes_backup(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), export_custom_nodes_manifest() (+58 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.09
Nodes (12): DarwinPTYHandle, .processIdentifier, PTYHandleProtocol, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed (+4 more)

### Community 58 - "ComfyColab_App/comfycolab/downloader.py"
Cohesion: 0.08
Nodes (18): run_download(), download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders() (+10 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.14
Nodes (5): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop

### Community 61 - "AnyView"
Cohesion: 0.21
Nodes (6): .body, AnyFLXItemSeparatorStyle, FLXDefaultItemSeparatorStyle, FLXItemSeparatorStyle, Content, .body

### Community 62 - "AnyFLXAvatarStyle"
Cohesion: 0.20
Nodes (7): AnyFLXAvatarStyle, EnvironmentValues, .flxAvatarStyle, FLXAvatarStyle, FLXAvatarStyleKey, FLXDefaultAvatarStyle, View

### Community 65 - "SSHCommandBuilder"
Cohesion: 0.06
Nodes (14): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady (+6 more)

### Community 67 - "Equatable"
Cohesion: 0.12
Nodes (13): AppState, bootstrapping, error, .hasRemoteRuntime, idle, .isActiveSession, preFlight, provisioning (+5 more)

### Community 68 - "check_secrets.py"
Cohesion: 0.07
Nodes (22): Finding, format_findings(), _git_output(), _is_allowed_test_placeholder(), is_forbidden_filename(), _is_test_path(), main(), mask_secret() (+14 more)

### Community 69 - "TelemetrySnapshot"
Cohesion: 0.11
Nodes (18): StopVerificationResult, remainingActive, unverified, verifiedClear, TelemetrySnapshot, .hasActiveQueueWork, .ramUsageRatio, .vramUsageRatio (+10 more)

### Community 71 - "EnvironmentValues"
Cohesion: 0.24
Nodes (4): .body, AnyFLXItemDescriptionStyle, FLXDefaultItemDescriptionStyle, FLXItemDescriptionStyle

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "AppSettings"
Cohesion: 0.09
Nodes (19): .languageSwitchPill, SettingsView, .body, .disclosureCard, .footerBar, .isDrivePathValid, .isFormValid, .isIdleMinutesValid (+11 more)

### Community 76 - "AppLanguage"
Cohesion: 0.05
Nodes (26): AccountSetupView, .authTintColor, .body, .isBusyWithRuntime, .language, .report, RemoteSessionItemRow, StopAllSessionsAlertModifier (+18 more)

### Community 77 - "GPUType"
Cohesion: 0.12
Nodes (11): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+3 more)

### Community 79 - "FLXCardStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXCardDescriptionStyle, AnyFLXCardStyle, AnyFLXCardTitleStyle, EnvironmentValues, .flxCardDescriptionStyle (+23 more)

### Community 80 - "ModelDownloaderSheet"
Cohesion: 0.12
Nodes (14): ModelDownloaderSheet, .accentColor, .batchEntryCount, .currentRequest, .headerView, .isFilenameValid, .isFolderValid, .isFormValid (+6 more)

### Community 83 - ".testReattachSessionRestoresLoRATrainingModeAndDualForward"
Cohesion: 0.18
Nodes (6): LoRATrainingTests, TrainingMockBrowserOpener, TrainingMockCommandRunner, TrainingMockHealthProbe, TrainingMockPortProber, TrainingMockSessionDiscovery

### Community 84 - "View"
Cohesion: 0.07
Nodes (29): FLXItem, FLXItemActions, .body, FLXItemContent, .body, FLXItemDescription, FLXItemFooter, .body (+21 more)

### Community 91 - "CodingKeys"
Cohesion: 0.10
Nodes (20): CodingKeys, autoCheckForUpdates, bootProfile, driveDataPath, enableOutputToInputSync, enableSageAttention, enableTailscaleHybrid, extraArgs (+12 more)

### Community 92 - "AppController"
Cohesion: 0.06
Nodes (19): AppController, ComfyColabApp, .body, MenuBarView, .actionsSection, .body, .language, .shouldShowMetrics (+11 more)

### Community 94 - "AnyFLXButtonStyle"
Cohesion: 0.24
Nodes (7): .body, AnyFLXButtonStyle, EnvironmentValues, .flxButtonStyleOverride, FLXButtonStyle, FLXButtonStyleOverrideKey, View

### Community 95 - "Foundation"
Cohesion: 0.09
Nodes (13): Combine, WebViewNavigationDecision, allow, cancel, download, openExternally, BootStageProfilerTests, DriveFileServiceTests (+5 more)

### Community 98 - "FLXSecureField"
Cohesion: 0.07
Nodes (22): FLXSecureField, .body, .borderColor, .borderWidth, FLXSecureFieldMetrics, FLXSecureTextFieldGroup, .body, .body (+14 more)

### Community 99 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 100 - "AppReleaseInfo"
Cohesion: 0.23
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

### Community 109 - "TestSSHTailscaleAndLocalConnect"
Cohesion: 0.10
Nodes (3): TestRequirementFiltersPixaromaAndBackup, fake_run(), TestSSHTailscaleAndLocalConnect

### Community 110 - "ComfyColabCore"
Cohesion: 0.29
Nodes (7): platform, settings, sources, type, sources, path, ComfyColabCore

### Community 111 - "Coordinator"
Cohesion: 0.07
Nodes (4): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator

### Community 112 - ".run"
Cohesion: 0.10
Nodes (20): ControlMasterCommandResult, .stderrString, .stdoutString, ControlMasterError, cancelled, controlSocketUnavailable, .errorDescription, ioFailed (+12 more)

### Community 113 - "TelemetryServiceError"
Cohesion: 0.19
Nodes (7): TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload, URLSessionTelemetryFetcher

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

### Community 116 - "FLXAvatarSize"
Cohesion: 0.14
Nodes (15): FLXAvatar, .body, FLXAvatarBadge, .body, FLXAvatarGroupCount, .body, FLXAvatarGroupCountBody, .body (+7 more)

### Community 117 - "PhoneVCamQRSheet"
Cohesion: 0.15
Nodes (9): MenuBarStatusLabel, .body, .compactLabel, .iconName, PhoneVCamQRSheet, .headerRow, .isSecureHTTPS, .qrCard (+1 more)

### Community 120 - ".liveInstallDMG"
Cohesion: 0.33
Nodes (3): AppUpdateInstallOutcome, openedDMG, willRelaunch

### Community 121 - "remote_bootstrap.sh"
Cohesion: 0.53
Nodes (4): detect_active_session_engine(), detect_active_session_mode(), server_healthy(), remote_bootstrap.sh script

### Community 122 - "FLXButtonStyleBody"
Cohesion: 0.18
Nodes (8): FLXButtonStyleBody, .backgroundColor, .borderColor, .foregroundColor, .isDestructive, .primaryBackground, .secondaryBackground, .variantForeground

### Community 125 - "AppError"
Cohesion: 0.13
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.12
Nodes (15): .body, AnyFLXBadgeStyle, EnvironmentValues, .flxBadgeStyle, FLXBadgeStyle, FLXBadgeStyleConfiguration, FLXBadgeStyleKey, FLXDefaultBadgeStyle (+7 more)

### Community 132 - "FLXButtonVariant"
Cohesion: 0.25
Nodes (6): FLXButtonVariant, ghost, link, outline, primary, secondary

### Community 133 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.04
Nodes (44): install_custom_nodes_requirements(), clone_or_update_comfyui(), enable_tcmalloc(), ensure_transformers_compatibility(), filter_torch_requirements(), find_tcmalloc_path(), _get_gpu_compute_capability(), get_pytorch_cuda_index_url() (+36 more)

### Community 134 - "BootstrapStage"
Cohesion: 0.14
Nodes (13): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+5 more)

### Community 135 - "AppUpdateError"
Cohesion: 0.20
Nodes (10): AppUpdateError, checksumMismatch, installFailed, invalidBundle, invalidResponse, network, noCompatibleAsset, noPublishedRelease (+2 more)

### Community 298 - "AnyFLXItemMediaStyle"
Cohesion: 0.29
Nodes (4): .body, AnyFLXItemMediaStyle, FLXDefaultItemMediaStyle, FLXItemMediaStyle

### Community 299 - "FLXProgressViewVariant"
Cohesion: 0.10
Nodes (16): .body, FLXProgressViewVariant, destructive, primary, secondary, AnyFLXProgressViewStyle, EnvironmentValues, .flxProgressViewStyleOverride (+8 more)

### Community 300 - "AnyFLXToggleStyle"
Cohesion: 0.18
Nodes (7): .body, AnyFLXToggleStyle, EnvironmentValues, .flxToggleStyleOverride, FLXToggleStyle, FLXToggleStyleOverrideKey, View

### Community 301 - "AnyFLXCollapsibleStyle"
Cohesion: 0.14
Nodes (11): .body, AnyFLXCollapsibleStyle, EnvironmentValues, .flxCollapsibleStyleOverride, FLXCollapsibleMetrics, FLXCollapsibleStyle, FLXCollapsibleStyleBody, .body (+3 more)

### Community 304 - "AnyFLXFieldLabelStyle"
Cohesion: 0.16
Nodes (10): .body, AnyFLXFieldLabelStyle, EnvironmentValues, .flxFieldLabelStyleOverride, FLXFieldLabelStyle, FLXFieldLabelStyleBody, .body, .labelText (+2 more)

### Community 305 - "AuthPromptSheet"
Cohesion: 0.08
Nodes (21): FLXTextFieldGroup, FLXTextFieldGroupAddon, .body, AuthPromptPresentation, colabOAuth, driveMount, .id, AuthPromptSheet (+13 more)

### Community 306 - "FLXSkeletonStyle.swift"
Cohesion: 0.13
Nodes (13): .body, AnyFLXSkeletonStyle, EnvironmentValues, .flxSkeletonStyle, FLXDefaultSkeletonStyle, FLXDefaultSkeletonStyleBody, .body, .opacity (+5 more)

### Community 307 - "FLXTypography"
Cohesion: 0.14
Nodes (16): FLXFontModifier, FLXTypography, body, callout, caption, caption2, footnote, headline (+8 more)

### Community 309 - "FLXTextEditor"
Cohesion: 0.12
Nodes (12): FLXTextEditor, .baseHeight, .body, .borderColor, .borderWidth, .height, FLXTextEditorMetrics, .textVerticalInset (+4 more)

### Community 310 - "SwiftUI"
Cohesion: 0.12
Nodes (10): AppKit, FlowActionRow, .body, ComfyColabCore, CoreImage, CoreImage.CIFilterBuiltins, SwiftUI, UniformTypeIdentifiers (+2 more)

### Community 311 - "VRAMOptimizationPreset"
Cohesion: 0.20
Nodes (7): VRAMOptimizationPreset, auto, highVRAM, .id, lowVRAM, manual, normalVRAM

### Community 312 - "DriveEntryKind"
Cohesion: 0.20
Nodes (10): DriveEntryKind, archive, audio, folder, image, model, other, .systemImage (+2 more)

### Community 313 - "FLXRadiusScale"
Cohesion: 0.07
Nodes (17): FLXTheme, EnvironmentValues, .flxTheme, FLXThemeKey, View, FLXTheme, FLXBorderWidth, FLXColorTokens (+9 more)

### Community 314 - "FLXDefaultItemMediaStyleBody"
Cohesion: 0.29
Nodes (6): FLXDefaultItemMediaStyleBody, .body, .mediaDiameter, FLXItemMediaStyleConfiguration, Content, .body

### Community 315 - "Equatable"
Cohesion: 0.09
Nodes (20): DriveDiskStats, CodingKeys, driveFreeBytes, driveTotalBytes, nvmeFreeBytes, nvmeTotalBytes, DriveListResponse, DrivePreviewPayload (+12 more)

### Community 316 - "FLXItemStyle.swift"
Cohesion: 0.19
Nodes (12): FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding, FLXItemDescriptionStyleKey, FLXItemMediaStyleKey, FLXItemMetrics (+4 more)

### Community 317 - "View"
Cohesion: 0.19
Nodes (10): FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyleBody, .body, FLXDefaultItemTitleStyleBody, .body, FLXItemDescriptionStyleConfiguration, FLXItemSeparatorStyleConfiguration (+2 more)

### Community 318 - "FLXDefaultAvatarStyleBody"
Cohesion: 0.33
Nodes (5): FLXAvatarStyleConfiguration, Content, .body, FLXDefaultAvatarStyleBody, .body

### Community 321 - "ColabSessionRecord"
Cohesion: 0.10
Nodes (19): ColabSessionRecord, .canReattach, .name, .stopIdentifier, DiscoverySource, cli, sessionsJson, DownloadMode (+11 more)

### Community 322 - "BootStageTiming"
Cohesion: 0.30
Nodes (4): BootStageProfiler, .timings, BootStageTiming, .id

### Community 323 - "AnyFLXItemStyle"
Cohesion: 0.27
Nodes (4): .body, AnyFLXItemStyle, FLXDefaultItemStyle, FLXItemStyle

### Community 324 - "WebViewNavigationHelper"
Cohesion: 0.13
Nodes (4): .comfyReelURL, .activeURL, WebViewNavigationHelper, WebViewPolicyTests

### Community 326 - "AnyFLXItemTitleStyle"
Cohesion: 0.28
Nodes (4): .body, AnyFLXItemTitleStyle, FLXDefaultItemTitleStyle, FLXItemTitleStyle

### Community 327 - "FLXBadgeVariant"
Cohesion: 0.22
Nodes (5): FLXBadgeVariant, destructive, outline, primary, secondary

### Community 332 - "LoRATrainingObjective"
Cohesion: 0.08
Nodes (24): LoRATrainingConfig, LoRATrainingEngine, aiToolkit, .displayName, .id, kohyaSS, LoRATrainingObjective, artStyle (+16 more)

### Community 334 - "FLXTextField"
Cohesion: 0.21
Nodes (5): FLXTextField, .body, .borderColor, .borderWidth, FLXTextFieldMetrics

### Community 335 - "FLXFieldLabelOrientation"
Cohesion: 0.25
Nodes (3): FLXFieldLabelOrientation, horizontal, vertical

### Community 336 - "LogConsoleView"
Cohesion: 0.22
Nodes (5): .detailSurface, LogConsoleView, .body, .filteredEntries, .language

### Community 360 - "EnvironmentValues"
Cohesion: 0.33
Nodes (6): EnvironmentValues, .flxItemDescriptionStyle, .flxItemMediaStyle, .flxItemSeparatorStyle, .flxItemStyle, .flxItemTitleStyle

### Community 361 - "CodingKeys"
Cohesion: 0.04
Nodes (55): CodingKeys, isDir, isProtected, kind, modifiedTs, name, relPath, sizeBytes (+47 more)

### Community 367 - "AppUpdateState"
Cohesion: 0.22
Nodes (9): AppUpdateState, available, checking, downloading, failed, idle, installing, openedInstaller (+1 more)

### Community 368 - "AppUpdateService.swift"
Cohesion: 0.29
Nodes (3): TrustedRedirectSessionDelegate, testSemanticVersionParsingAndComparison(), CryptoKit

### Community 394 - "FLXAvatar.swift"
Cohesion: 0.22
Nodes (5): FLXAvatarGroup, .body, FLXAvatarImage, .body, FLXAvatarMetrics

### Community 416 - "DrivePromptKind"
Cohesion: 0.50
Nodes (3): DrivePromptKind, pasteCode, pressEnter

## Knowledge Gaps
- **1024 isolated node(s):** `UserNotifications`, `overview`, `workspace`, `drive`, `account` (+1019 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 2065 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **311 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `String` connect `InMemoryTailscaleAuthKeyStore` to `.establishTunnelAndBootstrap`, `ColabOrchestrator`, `DriveExplorerView`, `GitHubReleasePayload`, `MockControlMasterExecutor`, `BootstrapStage`, `DriveFileService`, `AppUpdateError`, `PTYOutputParser`, `.telemetryStripBody`, `TelemetryService`, `.init`, `BootProfile`, `DashboardView`, `.init`, `.text`, `.startSteadyStateMonitoring`, `StorageHealthSnapshot`, `Sendable`, `AppDelegate`, `View`, `.spawn`, `LoRATrainingEngine`, `ComfyWebView`, `AuthPromptSheet`, `FLXTextEditor`, `SwiftUI`, `VRAMOptimizationPreset`, `DriveEntryKind`, `PTYSessionState`, `Equatable`, `LiveDownloadDelegate`, `ColabSessionRecord`, `SSHCommandBuilder`, `BootStageTiming`, `WebViewNavigationHelper`, `TelemetrySnapshot`, `AppStrings`, `AppSettings`, `AppLanguage`, `GPUType`, `FLXTextField`, `LoRATrainingObjective`, `LogConsoleView`, `ModelDownloaderSheet`, `.testReattachSessionRestoresLoRATrainingModeAndDualForward`, `View`, `CodingKeys`, `AppController`, `.appendLog`, `FLXSecureField`, `AppReleaseInfo`, `LoRAModelFamily`, `CodingKeys`, `Coordinator`, `AppUpdateState`, `.run`, `TelemetryServiceError`, `PhoneVCamQRSheet`, `.liveInstallDMG`, `AppError`?**
  _High betweenness centrality (0.173) - this node is a cross-community bridge._
- **Are the 46 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 46 INFERRED edges - model-reasoned connections that need verification._
- **What connects `UserNotifications`, `overview`, `workspace` to the rest of the system?**
  _1024 weakly-connected nodes found - possible missing edges._
- **Should `SavedColabAccount` be split into smaller, more focused modules?**
  _Cohesion score 0.08961038961038961 - nodes in this community are weakly interconnected._
- **Why does `AppStringKey` connect `AppStringKey` to `.text`, `Sendable`, `BootstrapStage`, `AppStrings`, `LoRATrainingEngine`?**
  _High betweenness centrality (0.096) - this node is a cross-community bridge._
- **Should `ColabOrchestrator` be split into smaller, more focused modules?**
  _Cohesion score 0.0510536398467433 - nodes in this community are weakly interconnected._
- **Why does `SwiftUI` connect `SwiftUI` to `AnyFLXBadgeStyle`, `FLXButtonVariant`, `FLXAvatar.swift`, `.telemetryStripBody`, `FLXEmptyStyle.swift`, `.text`, `View`, `FLXProgressViewVariant`, `AnyFLXToggleStyle`, `AnyFLXCollapsibleStyle`, `FLXFormFieldStyle.swift`, `AnyFLXFieldLabelStyle`, `AuthPromptSheet`, `FLXSkeletonStyle.swift`, `FLXTypography`, `FLXTextEditor`, `FLXRadiusScale`, `FLXItemStyle.swift`, `AnyFLXAvatarStyle`, `FLXBadgeVariant`, `FLXCollapsible`, `AppLanguage`, `FLXToggleStyleBody`, `FLXTextField`, `FLXCardStyle.swift`, `FLXFieldLabelOrientation`, `View`, `AnyFLXButtonStyle`, `FLXSecureField`?**
  _High betweenness centrality (0.064) - this node is a cross-community bridge._