# Graph Report - ComfyColab  (2026-12-25)

## Corpus Check
- 187 files · ~206,349 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 4960 nodes · 11261 edges · 423 communities (123 shown, 300 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 1211 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `5f0852b6`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- DriveExplorerView
- MockTunnelFactory
- MockAccountVault
- ComfyColab_App/comfycolab/ssh_tunnel.py
- AppStringKey
- steps
- DriveFileService
- subprocess
- PreFlightService
- InMemoryTailscaleAuthKeyStore
- PTYOutputParser
- ComfyColab_App/tests/test_comfycolab.py
- comfyColab_Notebook/comfycolab/ssh_tunnel.py
- common.sh
- .telemetryStripBody
- steps
- shutil
- ComfyColab_App/comfycolab/__init__.py
- MockTelemetryHTTPFetcher
- Sendable
- ComfyColab_App/comfycolab/cli.py
- os
- DashboardView
- FLXEmptyStyle.swift
- .text
- ColabOrchestrator.swift
- StorageHealthSnapshot
- TrainingSetupReport
- captioning.py
- AppDelegate
- View
- PTYSignal
- TrainingCaptionSection
- FLXFormFieldStyle.swift
- .stripANSI
- ComfyWebView
- os
- PTYSessionState
- ComfyColab_App/comfycolab/downloader.py
- IdleWatchdog
- .establishTunnelAndBootstrap
- FLXAvatarSize
- PortProbing
- TestHeadlessAndPreMountDrive
- AppState
- check_secrets.py
- Sendable
- PhoneVCamQRSheet
- base
- AppSettings
- Package.swift
- AppLanguage
- AppError
- GPUType
- FLXCardStyle.swift
- SavedColabAccount
- .testReattachSessionRestoresLoRATrainingModeAndDualForward
- .savedAccountsCard
- CodingKeys
- AppController
- TrainingStudioView
- BootStageTiming
- Foundation
- ColabOrchestrator
- FLXSecureField
- targets
- SemanticVersion
- BootstrapStage
- project.yml
- ComfyColab
- TestSSHTailscaleAndLocalConnect
- TestSSHTailscaleAndLocalConnect
- ComfyColabCore
- Coordinator
- .run
- ComfyColabCoreTests
- FLXButtonStyleBody
- WebViewNavigationHelper
- CodingKeys
- TestConfigAndNotebooks
- NotifyingIdleWatchdogAdapter
- AppUpdateService
- remote_bootstrap.sh
- AnyFLXButtonStyle
- build_dmg.sh
- build_app.sh
- CodingKeys
- comfycolab
- comfycolab
- AnyFLXBadgeStyle
- ModelDownloadError
- CodingKeys
- comfyColab_Notebook/comfycolab/tunnel.py
- .horizontalPadding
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
- CoreGraphics
- AuthPromptPresentation
- SwiftUI
- CodingKeys
- FLXRadiusScale
- MockTelemetryHTTPFetcher
- Equatable
- FLXButtonVariant
- FLXItemStyle.swift
- FLXCardDescription
- GitHubReleasePayload
- String
- FLXFormFieldDescription
- Configuration
- WebViewNavigationHelper
- AnyFLXItemTitleStyle
- TestSecretScanner
- ColabAuthStatus
- TestConfigAndNotebooks
- LoRAModelFamily
- CodingKeys
- FLXTextField
- CodingKey
- LogConsoleView
- FLXOpacity
- TelemetryService
- CodingKeys
- TelemetryServiceError
- AppUpdateState
- AppUpdateService.swift
- AppStrings
- FLXDefaultItemStyleBody
- CodingKeys
- CodingKeys
- TestDownloaderAndCuda
- TestStorageAndSymlinks
- CodingKeys
- CodingKeys
- CodingKeys
- AppSettings
- WebViewNavigationDecision

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 453 edges
2. `ColabOrchestrator` - 212 edges
3. `AppLanguage` - 78 edges
4. `FLXButton` - 53 edges
5. `FLXComfyCardStyle` - 50 edges
6. `MockTunnelFactory` - 48 edges
7. `FLXCard` - 48 edges
8. `LoRAModelFamily` - 47 edges
9. `AppController` - 47 edges
10. `TelemetrySnapshot` - 46 edges

## Surprising Connections (you probably didn't know these)
- `.datasetsRoot` --calls--> `TrainingJobDraft`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/Training/TrainingCaptionSection.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Models/TrainingStudio.swift
- `testSemanticVersionParsingAndComparison()` --calls--> `SemanticVersion`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Tests/ComfyColabCoreTests/AppUpdateServiceTests.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Services/AppUpdateService.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `run_auto_caption_cmd()` --uses--> `CaptionJobError`  [INFERRED]
  ComfyColab_App/comfycolab/cli.py → ComfyColab_App/comfycolab/captioning.py
- `.content` --calls--> `TrainingCaptionSection`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/Training/TrainingStudioView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/Training/TrainingCaptionSection.swift

## Import Cycles
- None detected.

## Communities (423 total, 300 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.15
Nodes (8): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting, KeychainColabAccountVault

### Community 1 - "DriveExplorerView"
Cohesion: 0.13
Nodes (9): DriveExplorerView, .actionButtonGroup, .activeTargetDirectory, .body, .inspectorPane, .treePane, DriveNode, .id (+1 more)

### Community 2 - "MockTunnelFactory"
Cohesion: 0.14
Nodes (18): ColabOrchestratorTests, InMemorySavedAccountStore, LockedRecorder, .events, .sentInputs, .spawnedCommands, MockAuthService, .signOutCount (+10 more)

### Community 3 - "MockAccountVault"
Cohesion: 0.06
Nodes (8): InlineIdleWatchdog, InlineTelemetryMonitor, MockAccountVault, .activeSessionMarker, .deleteCalls, .restoreCalls, .saveCalls, MockPTYHandle

### Community 4 - "ComfyColab_App/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (23): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+15 more)

### Community 5 - "AppStringKey"
Cohesion: 0.00
Nodes (447): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+439 more)

### Community 6 - "steps"
Cohesion: 0.09
Nodes (27): jobs, secret-scan, verify-python, verify-swift, python-version, version-dir, name, on (+19 more)

### Community 7 - "DriveFileService"
Cohesion: 0.15
Nodes (10): .connectedExplorer, DriveFileError, cancelled, commandFailed, .errorDescription, invalidPath, invalidPayload, notConnected (+2 more)

### Community 8 - "subprocess"
Cohesion: 0.06
Nodes (31): _compute_requirements_stamp(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url(), install_comfyreel_if_enabled() (+23 more)

### Community 10 - "PreFlightService"
Cohesion: 0.09
Nodes (14): AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL (+6 more)

### Community 11 - "InMemoryTailscaleAuthKeyStore"
Cohesion: 0.23
Nodes (3): InMemoryTailscaleAuthKeyStore, TailscaleAuthKeyStoring, Security

### Community 15 - "ComfyColab_App/tests/test_comfycolab.py"
Cohesion: 0.15
Nodes (18): classify_entry_kind(), delete_entry(), _disk_stats(), DriveFSError, is_protected_rel_path(), list_directory(), make_directory(), move_entry() (+10 more)

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (21): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+13 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - ".telemetryStripBody"
Cohesion: 0.14
Nodes (7): FLXSkeleton, LiquidGlassFormatters, .authDetailBody, .quickJumpBar, TelemetryStripCard, .body, .computeUnitsTile

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "shutil"
Cohesion: 0.05
Nodes (30): build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key(), _sync_remote_outputs_loop() (+22 more)

### Community 21 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.04
Nodes (41): load_model_subfolders(), create_compact_nodes_backup(), export_custom_nodes_manifest(), _get_preferred_backup_path(), _iter_backup_files(), load_custom_nodes_manifest(), load_default_nodes(), restore_custom_nodes_backup() (+33 more)

### Community 24 - "Sendable"
Cohesion: 0.09
Nodes (15): ColabSessionRecord, .canReattach, .name, .stopIdentifier, ColabAuthServicing, BrowserOpening, ColabSessionDiscovery, SessionDiscovering (+7 more)

### Community 26 - "ComfyColab_App/comfycolab/cli.py"
Cohesion: 0.07
Nodes (20): main(), run_auto_caption_cmd(), run_cleanup(), run_doctor(), run_download(), run_drive_fs(), run_prepare_training_cmd(), run_serve_headless() (+12 more)

### Community 27 - "os"
Cohesion: 0.04
Nodes (56): install_system_dependencies(), mount_google_drive(), _prepare_drive_data_dir(), _ensure_symlink(), setup_user_and_workflows(), _is_pid_alive(), _read_pid_file(), _server_alive() (+48 more)

### Community 29 - "DashboardView"
Cohesion: 0.05
Nodes (30): DashboardView, .activeReconnectAttempt, .body, .canShowTelemetry, .dashboardToolbarContent, .isAccountSwapBlocked, .isPreFlightReady, .isSessionBusy (+22 more)

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 32 - ".text"
Cohesion: 0.07
Nodes (69): FLXBadge, FLXButton, FLXCard, FLXCardContent, .body, FLXCardHeader, .body, FLXCardTitle (+61 more)

### Community 34 - "ColabOrchestrator.swift"
Cohesion: 0.12
Nodes (10): CommandTimeoutError, timedOut, CommandTimeoutExecutor, OnceContinuationGate, ReadinessProbeGate, TaskBag, TunnelAttemptOutcome, exited (+2 more)

### Community 36 - "StorageHealthSnapshot"
Cohesion: 0.08
Nodes (23): OptimizationAdvisor, OptimizationHint, OptimizationHintSeverity, info, tip, warning, StorageCleanupResult, CodingKeys (+15 more)

### Community 37 - "TrainingSetupReport"
Cohesion: 0.05
Nodes (51): DownloadBannerState, downloading, failed, saved, StudioMode, auto, manual, TrainingTemplateGallery (+43 more)

### Community 38 - "captioning.py"
Cohesion: 0.04
Nodes (20): _atomic_write_text(), CaptionJobError, _compose_caption(), _ensure_python_packages(), _florence_caption(), _is_pid_alive(), list_dataset_images(), _load_florence2() (+12 more)

### Community 41 - "View"
Cohesion: 0.06
Nodes (30): Color, AppState, .accentColor, .macroStageIndex, .symbolName, BrandAvatarIconView, .body, FLXComfyCardStyleBody (+22 more)

### Community 43 - "PTYSignal"
Cohesion: 0.12
Nodes (13): ParsePhase, bootstrapping, driveMount, provisioning, PTYSignal, bootstrapStage, colabAuthRequired, driveAuthPropagated (+5 more)

### Community 44 - "TrainingCaptionSection"
Cohesion: 0.05
Nodes (31): TrainingCaptionSection, .canStart, .captionStatus, .datasetsRoot, .isRunning, .isTriggerMissing, .request, AutoCaptionJobResult (+23 more)

### Community 45 - "FLXFormFieldStyle.swift"
Cohesion: 0.08
Nodes (30): .body, .body, .body, AnyFLXFormFieldDescriptionStyle, AnyFLXFormFieldErrorStyle, AnyFLXFormFieldStyle, EnvironmentValues, .flxFormFieldDescriptionStyle (+22 more)

### Community 46 - ".stripANSI"
Cohesion: 0.14
Nodes (9): ColabAuthError, .errorDescription, signOutFailed, ColabAuthService, ColabComputeUsage, .estimatedHoursRemaining, .formattedCompactSummary, KeychainTokenProbing (+1 more)

### Community 47 - "ComfyWebView"
Cohesion: 0.09
Nodes (11): ComfyWebView, .activeViewModel, .body, .comfyPaneActive, .effectiveRootURL, .glassToolbar, .isTailscaleRouteActive, .reelPaneActive (+3 more)

### Community 50 - "os"
Cohesion: 0.03
Nodes (55): load_model_subfolders(), _compute_requirements_stamp(), create_compact_nodes_backup(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements() (+47 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.06
Nodes (14): DarwinPTYHandle, .processIdentifier, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed, invalidUTF8Input (+6 more)

### Community 58 - "ComfyColab_App/comfycolab/downloader.py"
Cohesion: 0.07
Nodes (19): download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders(), filter_torch_requirements() (+11 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.15
Nodes (5): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop

### Community 61 - ".establishTunnelAndBootstrap"
Cohesion: 0.09
Nodes (6): GPUConfig, IdleWatchdogMonitoring, LocalHealthProbing, ReadinessModeBox, TelemetryMonitoring, PTYHandleProtocol

### Community 62 - "FLXAvatarSize"
Cohesion: 0.07
Nodes (26): .body, FLXAvatarBadge, .body, FLXAvatarGroupCount, .body, FLXAvatarGroupCountBody, .body, FLXAvatarSize (+18 more)

### Community 65 - "PortProbing"
Cohesion: 0.12
Nodes (5): PortProbing, SocketPortProbe, MockPortProbe, SSHCommandBuilderTests, Darwin

### Community 66 - "TestHeadlessAndPreMountDrive"
Cohesion: 0.05
Nodes (3): TestHeadlessAndPreMountDrive, TestRequirementFiltersPixaromaAndBackup, fake_run()

### Community 67 - "AppState"
Cohesion: 0.11
Nodes (16): AppState, bootstrapping, error, .hasRemoteRuntime, idle, .isActiveSession, preFlight, provisioning (+8 more)

### Community 68 - "check_secrets.py"
Cohesion: 0.07
Nodes (22): Finding, format_findings(), _git_output(), _is_allowed_test_placeholder(), is_forbidden_filename(), _is_test_path(), main(), mask_secret() (+14 more)

### Community 69 - "Sendable"
Cohesion: 0.06
Nodes (36): CaptionJobState, completed, failed, idle, .isActive, running, CaptionStatusSnapshot, .progressRatio (+28 more)

### Community 71 - "PhoneVCamQRSheet"
Cohesion: 0.14
Nodes (10): MenuBarStatusLabel, .body, .compactLabel, .iconName, PhoneVCamQRSheet, .body, .headerRow, .isSecureHTTPS (+2 more)

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "AppSettings"
Cohesion: 0.07
Nodes (22): BootProfile, balanced, custom, fast, full, .id, OpenMode, embeddedWebView (+14 more)

### Community 76 - "AppLanguage"
Cohesion: 0.05
Nodes (20): StopAllSessionsAlertModifier, StopVerificationBannerCard, .resolvedPresentation, UnlistedAssignmentsCallout, .body, View, ComfyReelPopoutView, .language (+12 more)

### Community 77 - "AppError"
Cohesion: 0.13
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 78 - "GPUType"
Cohesion: 0.06
Nodes (32): DashboardSection, account, drive, .id, logs, overview, .symbolName, workspace (+24 more)

### Community 79 - "FLXCardStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXCardDescriptionStyle, AnyFLXCardStyle, AnyFLXCardTitleStyle, EnvironmentValues, .flxCardDescriptionStyle (+23 more)

### Community 80 - "SavedColabAccount"
Cohesion: 0.18
Nodes (4): SavedAccountStoring, SavedColabAccount, .id, UserDefaultsSavedAccountStore

### Community 83 - ".testReattachSessionRestoresLoRATrainingModeAndDualForward"
Cohesion: 0.07
Nodes (12): LoRATrainingTests, TrainingMockBrowserOpener, TrainingMockCommandRunner, TrainingMockHealthProbe, TrainingMockPortProber, TrainingMockPTYHandle, TrainingMockPTYRunner, .spawnedCommands (+4 more)

### Community 84 - ".savedAccountsCard"
Cohesion: 0.05
Nodes (41): FLXAvatar, FLXAvatarFallback, .body, FLXAvatarGroup, .body, FLXAvatarImage, .body, FLXAvatarMetrics (+33 more)

### Community 91 - "CodingKeys"
Cohesion: 0.10
Nodes (20): CodingKeys, autoCheckForUpdates, bootProfile, driveDataPath, enableOutputToInputSync, enableSageAttention, enableTailscaleHybrid, extraArgs (+12 more)

### Community 92 - "AppController"
Cohesion: 0.07
Nodes (17): AppController, ComfyColabApp, .body, AccountSetupView, .authTintColor, .body, .isBusyWithRuntime, .language (+9 more)

### Community 93 - "TrainingStudioView"
Cohesion: 0.13
Nodes (12): TrainingStudioProgressPane, .isCompleted, .phase, .stateLabel, .status, TrainingStudioView, .body, .content (+4 more)

### Community 94 - "BootStageTiming"
Cohesion: 0.30
Nodes (4): BootStageProfiler, .timings, BootStageTiming, .id

### Community 95 - "Foundation"
Cohesion: 0.09
Nodes (11): Combine, testSemanticVersionParsingAndComparison(), BootStageProfilerTests, DriveFileServiceTests, ModelsAndStateTests, OptimizationAdvisorTests, MockFetcherError, connectionRefused (+3 more)

### Community 96 - "ColabOrchestrator"
Cohesion: 0.09
Nodes (5): .accountQuickSwitcherMenuContent, ColabOrchestrator, .canForceStopRemoteRuntime, .preferredWorkspaceURL, .isAutoCaptionRunning

### Community 98 - "FLXSecureField"
Cohesion: 0.07
Nodes (21): FLXSecureField, .body, .borderColor, .borderWidth, FLXSecureFieldMetrics, .body, .body, AnyFLXTextFieldGroupStyle (+13 more)

### Community 99 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 100 - "SemanticVersion"
Cohesion: 0.23
Nodes (3): AppReleaseInfo, SemanticVersion, .description

### Community 101 - "BootstrapStage"
Cohesion: 0.14
Nodes (13): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+5 more)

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
Cohesion: 0.14
Nodes (4): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator

### Community 112 - ".run"
Cohesion: 0.06
Nodes (27): ControlMasterCommandResult, .stderrString, .stdoutString, ControlMasterError, cancelled, controlSocketUnavailable, .errorDescription, ioFailed (+19 more)

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

### Community 115 - "FLXButtonStyleBody"
Cohesion: 0.18
Nodes (8): FLXButtonStyleBody, .backgroundColor, .borderColor, .foregroundColor, .isDestructive, .primaryBackground, .secondaryBackground, .variantForeground

### Community 117 - "CodingKeys"
Cohesion: 0.20
Nodes (10): CodingKeys, current, datasetRelPath, done, error, failed, model, skipped (+2 more)

### Community 118 - "TestConfigAndNotebooks"
Cohesion: 0.11
Nodes (3): TestConfigAndNotebooks, TestDownloaderAndCuda, TestStorageAndSymlinks

### Community 121 - "remote_bootstrap.sh"
Cohesion: 0.42
Nodes (7): detect_active_session_engine(), detect_active_session_mode(), detect_session_meta_state(), emit_training_prepared_marker(), emit_training_session_meta_marker(), server_healthy(), remote_bootstrap.sh script

### Community 122 - "AnyFLXButtonStyle"
Cohesion: 0.22
Nodes (7): .body, AnyFLXButtonStyle, EnvironmentValues, .flxButtonStyleOverride, FLXButtonStyle, FLXButtonStyleOverrideKey, View

### Community 125 - "CodingKeys"
Cohesion: 0.17
Nodes (12): CodingKeys, alpha, datasetRelativePath, learningRate, modelFamily, objective, persistHuggingFaceCache, rank (+4 more)

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.08
Nodes (20): .body, FLXBadgeVariant, destructive, outline, primary, secondary, AnyFLXBadgeStyle, EnvironmentValues (+12 more)

### Community 131 - "ModelDownloadError"
Cohesion: 0.22
Nodes (8): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady

### Community 132 - "CodingKeys"
Cohesion: 0.22
Nodes (9): CodingKeys, datasets, dirs, drivePath, engine, telemetryPort, templates, venvPython (+1 more)

### Community 133 - "comfyColab_Notebook/comfycolab/tunnel.py"
Cohesion: 0.08
Nodes (13): _get_gpu_compute_capability(), _probe_pytorch_cuda_subprocess(), main(), run_doctor(), enable_tcmalloc(), filter_torch_requirements(), find_tcmalloc_path(), _get_gpu_compute_capability() (+5 more)

### Community 135 - "AppUpdateError"
Cohesion: 0.20
Nodes (10): AppUpdateError, checksumMismatch, installFailed, invalidBundle, invalidResponse, network, noCompatibleAsset, noPublishedRelease (+2 more)

### Community 136 - "LiveDownloadDelegate"
Cohesion: 0.21
Nodes (3): LiveDownloadDelegate, LockedErrorBox, .value

### Community 298 - "AnyFLXItemMediaStyle"
Cohesion: 0.20
Nodes (7): FLXFormFieldErrorStyleKey, .body, AnyFLXItemMediaStyle, FLXDefaultItemMediaStyle, FLXItemDescriptionStyleKey, FLXItemMediaStyle, FLXItemMediaStyleKey

### Community 299 - "FLXProgressViewVariant"
Cohesion: 0.09
Nodes (16): .body, FLXProgressViewVariant, destructive, primary, secondary, AnyFLXProgressViewStyle, EnvironmentValues, .flxProgressViewStyleOverride (+8 more)

### Community 300 - "AnyFLXToggleStyle"
Cohesion: 0.15
Nodes (9): .body, AnyFLXToggleStyle, EnvironmentValues, .flxToggleStyleOverride, FLXToggleStyle, FLXToggleStyleOverrideKey, FLXToggleStyleBody, .body (+1 more)

### Community 301 - "AnyFLXCollapsibleStyle"
Cohesion: 0.09
Nodes (13): FLXCollapsible, .body, .isExpanded, AnyFLXCollapsibleStyle, EnvironmentValues, .flxCollapsibleStyleOverride, FLXCollapsibleMetrics, FLXCollapsibleStyle (+5 more)

### Community 304 - "AnyFLXFieldLabelStyle"
Cohesion: 0.06
Nodes (25): .body, FLXFieldLabelOrientation, horizontal, vertical, AnyFLXFieldLabelStyle, EnvironmentValues, .flxFieldLabelStyleOverride, FLXFieldLabelStyle (+17 more)

### Community 305 - "AuthPromptSheet"
Cohesion: 0.09
Nodes (18): FLXSecureTextFieldGroup, FLXTextFieldGroup, FLXTextFieldGroupAddon, .body, AuthPromptSheet, .authURL, .codePlaceholder, .footerActionsView (+10 more)

### Community 306 - "FLXSkeletonStyle.swift"
Cohesion: 0.13
Nodes (13): .body, AnyFLXSkeletonStyle, EnvironmentValues, .flxSkeletonStyle, FLXDefaultSkeletonStyle, FLXDefaultSkeletonStyleBody, .body, .opacity (+5 more)

### Community 307 - "FLXTypography"
Cohesion: 0.14
Nodes (16): FLXFontModifier, FLXTypography, body, callout, caption, caption2, footnote, headline (+8 more)

### Community 308 - "CoreGraphics"
Cohesion: 0.25
Nodes (3): FLXBorderWidth, FLXSpacing, CoreGraphics

### Community 309 - "AuthPromptPresentation"
Cohesion: 0.25
Nodes (4): AuthPromptPresentation, colabOAuth, driveMount, .id

### Community 310 - "SwiftUI"
Cohesion: 0.11
Nodes (10): AppKit, FlowActionRow, .body, ComfyColabCore, CoreImage, CoreImage.CIFilterBuiltins, SwiftUI, UniformTypeIdentifiers (+2 more)

### Community 312 - "CodingKeys"
Cohesion: 0.29
Nodes (7): CodingKeys, code, configPath, error, ok, pid, runName

### Community 313 - "FLXRadiusScale"
Cohesion: 0.11
Nodes (14): FLXTheme, EnvironmentValues, .flxTheme, FLXThemeKey, View, FLXTheme, FLXColorTokens, FLXRadiusScale (+6 more)

### Community 315 - "Equatable"
Cohesion: 0.07
Nodes (30): DriveDiskStats, CodingKeys, driveFreeBytes, driveTotalBytes, nvmeFreeBytes, nvmeTotalBytes, DriveEntryKind, archive (+22 more)

### Community 316 - "FLXButtonVariant"
Cohesion: 0.29
Nodes (6): FLXButtonVariant, ghost, link, outline, primary, secondary

### Community 317 - "FLXItemStyle.swift"
Cohesion: 0.13
Nodes (15): .body, AnyFLXItemSeparatorStyle, FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyle, FLXDefaultItemSeparatorStyleBody, .body, FLXDefaultItemTitleStyleBody (+7 more)

### Community 321 - "String"
Cohesion: 0.06
Nodes (14): GPUType, .vramSpecBadge, String, DownloadMode, batch, single, ModelDownloadRequest, .isValid (+6 more)

### Community 323 - "Configuration"
Cohesion: 0.13
Nodes (9): .body, .body, AnyFLXItemDescriptionStyle, AnyFLXItemStyle, FLXDefaultItemDescriptionStyle, FLXDefaultItemStyle, FLXItemDescriptionStyle, FLXItemStyle (+1 more)

### Community 324 - "WebViewNavigationHelper"
Cohesion: 0.21
Nodes (3): .comfyReelURL, .activeURL, WebViewPolicyTests

### Community 326 - "AnyFLXItemTitleStyle"
Cohesion: 0.15
Nodes (11): .body, AnyFLXItemTitleStyle, EnvironmentValues, .flxItemDescriptionStyle, .flxItemMediaStyle, .flxItemSeparatorStyle, .flxItemStyle, .flxItemTitleStyle (+3 more)

### Community 330 - "ColabAuthStatus"
Cohesion: 0.10
Nodes (12): ColabAuthStatus, checking, .email, error, .isSignedIn, signedIn, signedOut, unknown (+4 more)

### Community 332 - "LoRAModelFamily"
Cohesion: 0.04
Nodes (54): TrainingManualForm, .compatibleObjectives, .familyBinding, .validationMessage, LoRAModality, audioMusic, .id, image (+46 more)

### Community 333 - "CodingKeys"
Cohesion: 0.18
Nodes (10): CodingKeys, engine, mode, params, templateID, CodingKeys, engine, id (+2 more)

### Community 334 - "FLXTextField"
Cohesion: 0.10
Nodes (12): FLXTextField, .body, .borderColor, .borderWidth, FLXTextFieldMetrics, SessionModeCard, .activeTrainingConfig, .body (+4 more)

### Community 335 - "CodingKey"
Cohesion: 0.22
Nodes (8): CodingKeys, captionCount, imageCount, path, CodingKeys, browserDownloadURL, name, size

### Community 336 - "LogConsoleView"
Cohesion: 0.31
Nodes (4): LogConsoleView, .body, .filteredEntries, .language

### Community 340 - "TelemetryService"
Cohesion: 0.25
Nodes (4): TelemetryHTTPFetching, TelemetryService, TelemetryTaskHolder, URLSessionTelemetryFetcher

### Community 361 - "CodingKeys"
Cohesion: 0.20
Nodes (10): CodingKeys, base64, height, kind, mimeType, relPath, sizeBytes, text (+2 more)

### Community 362 - "TelemetryServiceError"
Cohesion: 0.26
Nodes (5): TelemetryHTTPResponse, TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload

### Community 367 - "AppUpdateState"
Cohesion: 0.22
Nodes (9): AppUpdateState, available, checking, downloading, failed, idle, installing, openedInstaller (+1 more)

### Community 368 - "AppUpdateService.swift"
Cohesion: 0.29
Nodes (4): AppUpdateInstallOutcome, openedDMG, willRelaunch, TrustedRedirectSessionDelegate

### Community 388 - "FLXDefaultItemStyleBody"
Cohesion: 0.12
Nodes (15): FLXDefaultItemMediaStyleBody, .body, .mediaDiameter, FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding (+7 more)

### Community 393 - "CodingKeys"
Cohesion: 0.22
Nodes (9): CodingKeys, autoStopOnComplete, datasetRelativePath, engine, modelFamily, objective, persistHuggingFaceCache, postCompleteGraceMinutes (+1 more)

### Community 394 - "CodingKeys"
Cohesion: 0.22
Nodes (9): CodingKeys, assets, body, draft, htmlURL, name, prerelease, publishedAt (+1 more)

### Community 417 - "CodingKeys"
Cohesion: 0.25
Nodes (8): CodingKeys, isDir, isProtected, kind, modifiedTs, name, relPath, sizeBytes

### Community 418 - "CodingKeys"
Cohesion: 0.25
Nodes (8): CodingKeys, activeJobName, currentStep, engine, gpuUtilizationPercent, lastExportedLora, state, totalSteps

### Community 430 - "CodingKeys"
Cohesion: 0.29
Nodes (7): CodingKeys, endpoint, gpu, id, isOrphaned, source, status

### Community 431 - "AppSettings"
Cohesion: 0.10
Nodes (14): .languageSwitchPill, SettingsView, .body, .isDrivePathValid, .isFormValid, .isIdleMinutesValid, .isPortValid, .isSessionNameValid (+6 more)

### Community 433 - "WebViewNavigationDecision"
Cohesion: 0.33
Nodes (5): WebViewNavigationDecision, allow, cancel, download, openExternally

## Knowledge Gaps
- **1177 isolated node(s):** `.captionStatus`, `.isRunning`, `.isTriggerMissing`, `.canStart`, `.request` (+1172 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 2268 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **300 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `String` connect `String` to `DriveExplorerView`, `MockTunnelFactory`, `ModelDownloadError`, `CodingKeys`, `MockAccountVault`, `DriveFileService`, `AppUpdateError`, `CodingKeys`, `CodingKeys`, `InMemoryTailscaleAuthKeyStore`, `.firstRegexMatch`, `PTYOutputParser`, `.telemetryStripBody`, `Sendable`, `DashboardView`, `.text`, `CodingKeys`, `CodingKeys`, `ColabOrchestrator.swift`, `StorageHealthSnapshot`, `TrainingSetupReport`, `AppDelegate`, `View`, `PTYSignal`, `TrainingCaptionSection`, `CodingKeys`, `ComfyWebView`, `AnyFLXFieldLabelStyle`, `AuthPromptSheet`, `AppSettings`, `.stripANSI`, `AuthPromptPresentation`, `PTYSessionState`, `CodingKeys`, `Equatable`, `.establishTunnelAndBootstrap`, `GitHubReleasePayload`, `PortProbing`, `WebViewNavigationHelper`, `Sendable`, `PhoneVCamQRSheet`, `.webView`, `AppSettings`, `AppLanguage`, `LoRAModelFamily`, `GPUType`, `FLXTextField`, `LogConsoleView`, `AppError`, `CodingKeys`, `CodingKey`, `.savedAccountsCard`, `.testReattachSessionRestoresLoRATrainingModeAndDualForward`, `CodingKeys`, `AppController`, `TrainingStudioView`, `BootStageTiming`, `ColabOrchestrator`, `FLXSecureField`, `SemanticVersion`, `BootstrapStage`, `.init`, `CodingKeys`, `TelemetryServiceError`, `Coordinator`, `AppUpdateState`, `.run`, `AppStrings`, `TelemetryAndWatchdogTests`, `WebViewNavigationHelper`, `CodingKeys`, `AppUpdateService`, `CodingKeys`?**
  _High betweenness centrality (0.170) - this node is a cross-community bridge._
- **Are the 50 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 50 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.captionStatus`, `.isRunning`, `.isTriggerMissing` to the rest of the system?**
  _1177 weakly-connected nodes found - possible missing edges._
- **Should `SavedColabAccount` be split into smaller, more focused modules?**
  _Cohesion score 0.14509246088193456 - nodes in this community are weakly interconnected._
- **Why does `AppStringKey` connect `AppStringKey` to `.text`, `BootstrapStage`, `GPUType`, `AppStrings`, `Sendable`?**
  _High betweenness centrality (0.133) - this node is a cross-community bridge._
- **Should `DriveExplorerView` be split into smaller, more focused modules?**
  _Cohesion score 0.12660028449502134 - nodes in this community are weakly interconnected._
- **Why does `ColabOrchestrator` connect `ColabOrchestrator` to `SavedColabAccount`, `MockTunnelFactory`, `DriveFileService`, `PreFlightService`, `InMemoryTailscaleAuthKeyStore`, `.telemetryStripBody`, `Sendable`, `DashboardView`, `.text`, `ColabOrchestrator.swift`, `StorageHealthSnapshot`, `TrainingSetupReport`, `AppDelegate`, `View`, `TrainingCaptionSection`, `.stripANSI`, `AppSettings`, `ComfyWebView`, `AuthPromptSheet`, `PTYSessionState`, `.establishTunnelAndBootstrap`, `String`, `PortProbing`, `Sendable`, `PhoneVCamQRSheet`, `AppSettings`, `ColabAuthStatus`, `AppLanguage`, `LoRAModelFamily`, `FLXTextField`, `LogConsoleView`, `SavedColabAccount`, `.testReattachSessionRestoresLoRATrainingModeAndDualForward`, `AppController`, `TrainingStudioView`, `BootStageTiming`, `Foundation`, `.run`?**
  _High betweenness centrality (0.065) - this node is a cross-community bridge._