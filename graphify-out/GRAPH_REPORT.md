# Graph Report - ComfyColab  (2026-12-24)

## Corpus Check
- 177 files · ~185,824 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 4528 nodes · 10070 edges · 411 communities (120 shown, 291 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 1106 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `2dbebd4d`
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
- ComfyColab_App/comfycolab/tunnel.py
- subprocess
- Sendable
- BootProfile
- ComfyColab_App/comfycolab/__init__.py
- DashboardView
- FLXEmptyStyle.swift
- .text
- .establishTunnelAndBootstrap
- StorageHealthSnapshot
- Sendable
- comfyColab_Notebook/tests/test_comfycolab.py
- AppDelegate
- View
- comfyColab_Notebook/comfycolab/tunnel.py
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
- PortProbing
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
- markdown_sections.py
- View
- CodingKeys
- AppController
- SSHCommandBuilder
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
- PTYSignal
- ComfyColabCoreTests
- ComfyColab_App/tests/test_comfycolab.py
- FLXAvatarSize
- CodingKeys
- TestConfigAndNotebooks
- .buildRemoteBootstrapShellCommand
- AppUpdateService
- remote_bootstrap.sh
- FLXButtonStyleBody
- build_dmg.sh
- build_app.sh
- AppError
- comfycolab
- comfycolab
- AnyFLXBadgeStyle
- ModelDownloadRequest
- FLXButtonVariant
- ComfyColab_App/comfycolab/__init__.py
- BootstrapStage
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
- MockAccountVault
- FLXTextEditor
- SwiftUI
- CodingKeys
- FLXRadiusScale
- Configuration
- Equatable
- FLXItemStyle.swift
- View
- FLXDefaultAvatarStyleBody
- CodingKeys
- Hashable
- BootStageTiming
- FLXItemStyle.swift
- WebViewNavigationHelper
- AnyFLXItemTitleStyle
- CodingKeys
- AppStrings
- CodingKeys
- TestConfigAndNotebooks
- LoRATrainingObjective
- FLXToggleStyleBody
- FLXTextField
- CodingKey
- LogConsoleView
- FLXOpacity
- ModelDownloadError
- EnvironmentValues
- CodingKeys
- CodingKeys
- AppUpdateState
- AppUpdateService.swift
- .horizontalPadding
- .init
- CodingKeys
- FLXCardDescription
- TestSecretScanner
- GitHubReleasePayload
- FLXAvatar.swift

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
- `testSemanticVersionParsingAndComparison()` --calls--> `SemanticVersion`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Tests/ComfyColabCoreTests/AppUpdateServiceTests.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Services/AppUpdateService.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.body` --calls--> `ComfyWKWebViewRepresentable`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyReelPopoutView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyHostingWKWebView.swift
- `.webSurface` --calls--> `ComfyWKWebViewRepresentable`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyWebView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyHostingWKWebView.swift
- `.overviewContent` --calls--> `TelemetryStripCard`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/Overview/TelemetryStripCard.swift

## Import Cycles
- None detected.

## Communities (411 total, 291 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.09
Nodes (12): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting, KeychainColabAccountVault (+4 more)

### Community 1 - "json"
Cohesion: 0.08
Nodes (17): main(), run_cleanup(), run_doctor(), run_download(), run_drive_fs(), run_serve_headless(), run_serve_training(), run_sync_daemons_cmd() (+9 more)

### Community 2 - "MockTunnelFactory"
Cohesion: 0.16
Nodes (18): ColabOrchestratorTests, InMemorySavedAccountStore, LockedRecorder, .events, .sentInputs, .spawnedCommands, MockAuthService, .signOutCount (+10 more)

### Community 3 - "DriveExplorerView"
Cohesion: 0.12
Nodes (10): DriveExplorerView, .actionButtonGroup, .activeTargetDirectory, .body, .inspectorPane, .quickJumpBar, .treePane, DriveNode (+2 more)

### Community 4 - "ComfyColab_App/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (24): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+16 more)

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
Nodes (26): _compute_requirements_stamp(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url() (+18 more)

### Community 10 - "PreFlightService"
Cohesion: 0.08
Nodes (15): AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL (+7 more)

### Community 11 - "InMemoryTailscaleAuthKeyStore"
Cohesion: 0.08
Nodes (10): GPUType, .vramSpecBadge, String, .emailInitials, InMemoryTailscaleAuthKeyStore, KeychainTailscaleAuthKeyStore, TailscaleSecretStoreError, .errorDescription (+2 more)

### Community 15 - "ComfyColab_App/tests/test_comfycolab.py"
Cohesion: 0.16
Nodes (17): classify_entry_kind(), delete_entry(), _disk_stats(), DriveFSError, is_protected_rel_path(), list_directory(), make_directory(), move_entry() (+9 more)

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (20): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+12 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - ".telemetryStripBody"
Cohesion: 0.08
Nodes (15): MenuBarStatusLabel, .body, .compactLabel, .iconName, FLXCardFooter, .body, FLXSkeleton, .body (+7 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "shutil"
Cohesion: 0.10
Nodes (16): build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key(), _sync_remote_outputs_loop() (+8 more)

### Community 21 - "ComfyColab_App/comfycolab/tunnel.py"
Cohesion: 0.06
Nodes (22): load_model_subfolders(), filter_torch_requirements(), _get_gpu_compute_capability(), get_pytorch_cuda_index_url(), install_comfyui_requirements(), _probe_pytorch_cuda_subprocess(), verify_pytorch_cuda(), validate_and_heal_symlinks() (+14 more)

### Community 23 - "subprocess"
Cohesion: 0.08
Nodes (24): create_compact_nodes_backup(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url() (+16 more)

### Community 24 - "Sendable"
Cohesion: 0.08
Nodes (20): ColabSessionRecord, .canReattach, .name, .stopIdentifier, ColabAuthServicing, BrowserOpening, ColabSessionDiscovery, CommandTimeoutError (+12 more)

### Community 26 - "BootProfile"
Cohesion: 0.11
Nodes (13): BootProfile, balanced, custom, fast, full, .id, VRAMOptimizationPreset, auto (+5 more)

### Community 27 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.05
Nodes (36): install_system_dependencies(), mount_google_drive(), _prepare_drive_data_dir(), _ensure_symlink(), _is_pid_alive(), _read_pid_file(), _server_alive(), collect_queue_payload() (+28 more)

### Community 29 - "DashboardView"
Cohesion: 0.05
Nodes (36): LiquidGlassCanvasBackdrop, .body, LiquidGlassPalette, .body, .workspaceModeSwitcher, DashboardView, .activeReconnectAttempt, .body (+28 more)

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 32 - ".text"
Cohesion: 0.07
Nodes (72): FLXAvatar, FLXAvatarFallback, .body, FLXBadge, FLXButton, FLXCard, FLXCardContent, .body (+64 more)

### Community 34 - ".establishTunnelAndBootstrap"
Cohesion: 0.09
Nodes (13): SessionKind, comfyUI, loraTraining, LocalHealthProbing, ReadinessModeBox, ReadinessProbeGate, TaskBag, TunnelAttemptOutcome (+5 more)

### Community 36 - "StorageHealthSnapshot"
Cohesion: 0.08
Nodes (25): DownloadBannerState, downloading, failed, saved, OptimizationAdvisor, OptimizationHint, OptimizationHintSeverity, info (+17 more)

### Community 37 - "Sendable"
Cohesion: 0.12
Nodes (6): TrainingMockBrowserOpener, TrainingMockCommandRunner, TrainingMockHealthProbe, TrainingMockPTYHandle, TrainingMockPTYRunner, .spawnedCommands

### Community 38 - "comfyColab_Notebook/tests/test_comfycolab.py"
Cohesion: 0.08
Nodes (3): TestDownloaderAndCuda, TestPatchesSecurityAndIdempotency, TestStorageAndSymlinks

### Community 41 - "View"
Cohesion: 0.09
Nodes (16): Color, AppState, .accentColor, .macroStageIndex, .symbolName, BrandAvatarIconView, .body, FLXComfyCardStyleBody (+8 more)

### Community 43 - "comfyColab_Notebook/comfycolab/tunnel.py"
Cohesion: 0.10
Nodes (14): stop_ssh_tunnel_processes(), build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), run_comfyui() (+6 more)

### Community 44 - "LoRATrainingEngine"
Cohesion: 0.08
Nodes (27): DashboardSection, account, drive, .id, logs, overview, .symbolName, workspace (+19 more)

### Community 45 - "FLXFormFieldStyle.swift"
Cohesion: 0.08
Nodes (30): .body, .body, .body, AnyFLXFormFieldDescriptionStyle, AnyFLXFormFieldErrorStyle, AnyFLXFormFieldStyle, EnvironmentValues, .flxFormFieldDescriptionStyle (+22 more)

### Community 46 - "ColabAuthService"
Cohesion: 0.06
Nodes (21): ColabAuthError, .errorDescription, signOutFailed, ColabAuthService, ColabAuthStatus, checking, .email, error (+13 more)

### Community 47 - "ComfyWebView"
Cohesion: 0.08
Nodes (13): ComfyReelPopoutView, .language, ComfyWebView, .activeViewModel, .body, .comfyPaneActive, .effectiveRootURL, .glassToolbar (+5 more)

### Community 50 - "os"
Cohesion: 0.04
Nodes (51): main(), run_doctor(), load_model_subfolders(), install_custom_nodes_requirements(), download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text() (+43 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.06
Nodes (15): DarwinPTYHandle, .processIdentifier, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed, invalidUTF8Input (+7 more)

### Community 58 - "ComfyColab_App/comfycolab/downloader.py"
Cohesion: 0.13
Nodes (9): download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders(), run_downloader_ui() (+1 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.05
Nodes (17): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop, TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryService (+9 more)

### Community 61 - "AnyView"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemSeparatorStyle, FLXDefaultItemSeparatorStyle, FLXItemSeparatorStyle, FLXItemSeparatorStyleKey

### Community 62 - "AnyFLXAvatarStyle"
Cohesion: 0.19
Nodes (8): .body, AnyFLXAvatarStyle, EnvironmentValues, .flxAvatarStyle, FLXAvatarStyle, FLXAvatarStyleKey, FLXDefaultAvatarStyle, View

### Community 65 - "PortProbing"
Cohesion: 0.18
Nodes (4): PortProbing, SocketPortProbe, TrainingMockPortProber, MockPortProbe

### Community 66 - "TestHeadlessAndPreMountDrive"
Cohesion: 0.05
Nodes (3): TestHeadlessAndPreMountDrive, TestRequirementFiltersPixaromaAndBackup, fake_run()

### Community 67 - "Equatable"
Cohesion: 0.11
Nodes (16): AppState, bootstrapping, error, .hasRemoteRuntime, idle, .isActiveSession, preFlight, provisioning (+8 more)

### Community 68 - "check_secrets.py"
Cohesion: 0.14
Nodes (14): Finding, format_findings(), _git_output(), _is_allowed_test_placeholder(), is_forbidden_filename(), _is_test_path(), main(), mask_secret() (+6 more)

### Community 69 - "TelemetrySnapshot"
Cohesion: 0.11
Nodes (18): StopVerificationResult, remainingActive, unverified, verifiedClear, TelemetrySnapshot, .hasActiveQueueWork, .ramUsageRatio, .vramUsageRatio (+10 more)

### Community 71 - "EnvironmentValues"
Cohesion: 0.33
Nodes (4): .body, AnyFLXItemDescriptionStyle, FLXDefaultItemDescriptionStyle, FLXItemDescriptionStyle

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "AppSettings"
Cohesion: 0.09
Nodes (14): .languageSwitchPill, SettingsView, .body, .isDrivePathValid, .isFormValid, .isIdleMinutesValid, .isPortValid, .isSessionNameValid (+6 more)

### Community 76 - "AppLanguage"
Cohesion: 0.06
Nodes (20): RemoteSessionItemRow, StopAllSessionsAlertModifier, StopVerificationBannerCard, .resolvedPresentation, UnlistedAssignmentsCallout, .body, View, .overviewContent (+12 more)

### Community 77 - "GPUType"
Cohesion: 0.16
Nodes (10): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+2 more)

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
Cohesion: 0.07
Nodes (26): FLXItem, FLXItemActions, .body, FLXItemContent, .body, FLXItemDescription, FLXItemFooter, .body (+18 more)

### Community 91 - "CodingKeys"
Cohesion: 0.10
Nodes (20): CodingKeys, autoCheckForUpdates, bootProfile, driveDataPath, enableOutputToInputSync, enableSageAttention, enableTailscaleHybrid, extraArgs (+12 more)

### Community 92 - "AppController"
Cohesion: 0.05
Nodes (17): AppController, ComfyColabApp, .body, NotifyingIdleWatchdogAdapter, AccountSetupView, .authTintColor, .body, .isBusyWithRuntime (+9 more)

### Community 94 - "AnyFLXButtonStyle"
Cohesion: 0.22
Nodes (7): .body, AnyFLXButtonStyle, EnvironmentValues, .flxButtonStyleOverride, FLXButtonStyle, FLXButtonStyleOverrideKey, View

### Community 95 - "Foundation"
Cohesion: 0.09
Nodes (11): Combine, testSemanticVersionParsingAndComparison(), BootStageProfilerTests, DriveFileServiceTests, ModelsAndStateTests, OptimizationAdvisorTests, MockFetcherError, connectionRefused (+3 more)

### Community 96 - "ColabOrchestrator"
Cohesion: 0.08
Nodes (5): .accountQuickSwitcherMenuContent, ColabOrchestrator, .canForceStopRemoteRuntime, .preferredWorkspaceURL, IdleWatchdogMonitoring

### Community 98 - "FLXSecureField"
Cohesion: 0.08
Nodes (20): FLXSecureField, .body, .borderColor, .borderWidth, FLXSecureFieldMetrics, .body, AnyFLXTextFieldGroupStyle, EnvironmentValues (+12 more)

### Community 99 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 100 - "AppReleaseInfo"
Cohesion: 0.23
Nodes (3): AppReleaseInfo, SemanticVersion, .description

### Community 101 - "LoRAModelFamily"
Cohesion: 0.07
Nodes (23): LoRAModelFamily, aceStep15, aceStep15XL, .defaultBaseRepo, flux, flux2, .id, krea2 (+15 more)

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
Cohesion: 0.07
Nodes (24): ControlMasterCommandResult, .stderrString, .stdoutString, ControlMasterError, cancelled, controlSocketUnavailable, .errorDescription, ioFailed (+16 more)

### Community 113 - "PTYSignal"
Cohesion: 0.15
Nodes (12): ParsePhase, bootstrapping, driveMount, provisioning, PTYSignal, bootstrapStage, colabAuthRequired, driveAuthPropagated (+4 more)

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

### Community 115 - "ComfyColab_App/tests/test_comfycolab.py"
Cohesion: 0.07
Nodes (3): TestDownloaderAndCuda, TestPatchesSecurityAndIdempotency, TestStorageAndSymlinks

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

### Community 125 - "AppError"
Cohesion: 0.13
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.08
Nodes (20): .body, FLXBadgeVariant, destructive, outline, primary, secondary, AnyFLXBadgeStyle, EnvironmentValues (+12 more)

### Community 132 - "FLXButtonVariant"
Cohesion: 0.17
Nodes (6): FLXButtonVariant, ghost, link, outline, primary, secondary

### Community 133 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.06
Nodes (28): create_compact_nodes_backup(), _get_preferred_backup_path(), restore_custom_nodes_backup(), _supports_zstd(), clone_or_update_comfyui(), enable_tcmalloc(), ensure_transformers_compatibility(), setup_timezone() (+20 more)

### Community 134 - "BootstrapStage"
Cohesion: 0.14
Nodes (13): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+5 more)

### Community 135 - "AppUpdateError"
Cohesion: 0.20
Nodes (10): AppUpdateError, checksumMismatch, installFailed, invalidBundle, invalidResponse, network, noCompatibleAsset, noPublishedRelease (+2 more)

### Community 298 - "AnyFLXItemMediaStyle"
Cohesion: 0.27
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
Cohesion: 0.07
Nodes (24): FLXItemGroup, .body, FLXSecureTextFieldGroup, FLXTextFieldGroup, .body, FLXTextFieldGroupAddon, .body, AuthPromptPresentation (+16 more)

### Community 306 - "FLXSkeletonStyle.swift"
Cohesion: 0.13
Nodes (12): AnyFLXSkeletonStyle, EnvironmentValues, .flxSkeletonStyle, FLXDefaultSkeletonStyle, FLXDefaultSkeletonStyleBody, .body, .opacity, FLXSkeletonMetrics (+4 more)

### Community 307 - "FLXTypography"
Cohesion: 0.11
Nodes (16): FLXFontModifier, FLXTypography, body, callout, caption, caption2, footnote, headline (+8 more)

### Community 308 - "MockAccountVault"
Cohesion: 0.05
Nodes (9): TelemetryMonitoring, InlineIdleWatchdog, InlineTelemetryMonitor, MockAccountVault, .activeSessionMarker, .deleteCalls, .restoreCalls, .saveCalls (+1 more)

### Community 309 - "FLXTextEditor"
Cohesion: 0.12
Nodes (12): FLXTextEditor, .baseHeight, .body, .borderColor, .borderWidth, .height, FLXTextEditorMetrics, .textVerticalInset (+4 more)

### Community 310 - "SwiftUI"
Cohesion: 0.11
Nodes (11): AppKit, AppNotificationDispatcher, FlowActionRow, .body, ComfyColabCore, CoreImage, CoreImage.CIFilterBuiltins, SwiftUI (+3 more)

### Community 312 - "CodingKeys"
Cohesion: 0.22
Nodes (9): CodingKeys, assets, body, draft, htmlURL, name, prerelease, publishedAt (+1 more)

### Community 313 - "FLXRadiusScale"
Cohesion: 0.07
Nodes (17): FLXTheme, EnvironmentValues, .flxTheme, FLXThemeKey, View, FLXTheme, FLXBorderWidth, FLXColorTokens (+9 more)

### Community 315 - "Equatable"
Cohesion: 0.08
Nodes (25): DriveDiskStats, DriveEntryKind, archive, audio, folder, image, model, other (+17 more)

### Community 316 - "FLXItemStyle.swift"
Cohesion: 0.13
Nodes (13): FLXDefaultItemMediaStyleBody, .body, .mediaDiameter, FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding (+5 more)

### Community 317 - "View"
Cohesion: 0.17
Nodes (10): FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyleBody, .body, FLXDefaultItemTitleStyleBody, .body, FLXItemDescriptionStyleConfiguration, FLXItemSeparatorStyleConfiguration (+2 more)

### Community 318 - "FLXDefaultAvatarStyleBody"
Cohesion: 0.33
Nodes (5): FLXAvatarStyleConfiguration, Content, .body, FLXDefaultAvatarStyleBody, .body

### Community 319 - "CodingKeys"
Cohesion: 0.25
Nodes (8): CodingKeys, activeJobName, currentStep, engine, gpuUtilizationPercent, lastExportedLora, state, totalSteps

### Community 321 - "Hashable"
Cohesion: 0.09
Nodes (21): OpenMode, embeddedWebView, externalBrowser, DiscoverySource, cli, sessionsJson, DownloadMode, batch (+13 more)

### Community 322 - "BootStageTiming"
Cohesion: 0.30
Nodes (4): BootStageProfiler, .timings, BootStageTiming, .id

### Community 323 - "FLXItemStyle.swift"
Cohesion: 0.26
Nodes (8): FLXFormFieldDescriptionStyleKey, .body, AnyFLXItemStyle, FLXDefaultItemStyle, FLXItemDescriptionStyleKey, FLXItemMediaStyleKey, FLXItemStyle, FLXItemStyleKey

### Community 324 - "WebViewNavigationHelper"
Cohesion: 0.13
Nodes (4): .comfyReelURL, .activeURL, WebViewNavigationHelper, WebViewPolicyTests

### Community 326 - "AnyFLXItemTitleStyle"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemTitleStyle, FLXDefaultItemTitleStyle, FLXItemTitleStyle, FLXItemTitleStyleKey

### Community 327 - "CodingKeys"
Cohesion: 0.25
Nodes (8): CodingKeys, driveFreeBytes, driveTotalBytes, fetchedAt, nvmeFreeBytes, nvmeTotalBytes, reclaimableJunkBytes, reclaimableJunkCount

### Community 330 - "CodingKeys"
Cohesion: 0.29
Nodes (7): CodingKeys, endpoint, gpu, id, isOrphaned, source, status

### Community 332 - "LoRATrainingObjective"
Cohesion: 0.08
Nodes (24): LoRAModality, audioMusic, .id, image, video, LoRATrainingConfig, LoRATrainingObjective, artStyle (+16 more)

### Community 334 - "FLXTextField"
Cohesion: 0.21
Nodes (5): FLXTextField, .body, .borderColor, .borderWidth, FLXTextFieldMetrics

### Community 335 - "CodingKey"
Cohesion: 0.40
Nodes (4): CodingKeys, browserDownloadURL, name, size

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

### Community 362 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, driveFreeBytes, driveTotalBytes, nvmeFreeBytes, nvmeTotalBytes

### Community 367 - "AppUpdateState"
Cohesion: 0.20
Nodes (9): AppUpdateState, available, checking, downloading, failed, idle, installing, openedInstaller (+1 more)

### Community 368 - "AppUpdateService.swift"
Cohesion: 0.29
Nodes (4): AppUpdateInstallOutcome, openedDMG, willRelaunch, TrustedRedirectSessionDelegate

### Community 375 - "CodingKeys"
Cohesion: 0.25
Nodes (8): CodingKeys, isDir, isProtected, kind, modifiedTs, name, relPath, sizeBytes

### Community 394 - "FLXAvatar.swift"
Cohesion: 0.22
Nodes (5): FLXAvatarGroup, .body, FLXAvatarImage, .body, FLXAvatarMetrics

## Knowledge Gaps
- **1026 isolated node(s):** `.description`, `idle`, `checking`, `upToDate`, `available` (+1021 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 2066 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **291 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `String` connect `InMemoryTailscaleAuthKeyStore` to `MockTunnelFactory`, `DriveExplorerView`, `FLXButtonVariant`, `ModelDownloadRequest`, `BootstrapStage`, `DriveFileService`, `AppUpdateError`, `GitHubReleasePayload`, `PTYOutputParser`, `.telemetryStripBody`, `Sendable`, `BootProfile`, `DashboardView`, `.text`, `.establishTunnelAndBootstrap`, `StorageHealthSnapshot`, `Sendable`, `View`, `LoRATrainingEngine`, `ComfyWebView`, `AuthPromptSheet`, `MockAccountVault`, `FLXTextEditor`, `SwiftUI`, `PTYSessionState`, `CodingKeys`, `.shouldAutoOpenBrowser`, `Equatable`, `IdleWatchdog`, `CodingKeys`, `Hashable`, `BootStageTiming`, `WebViewNavigationHelper`, `TelemetrySnapshot`, `CodingKeys`, `AppStrings`, `AppSettings`, `CodingKeys`, `AppLanguage`, `GPUType`, `FLXTextField`, `LoRATrainingObjective`, `LogConsoleView`, `ModelDownloaderSheet`, `CodingKey`, `View`, `ModelDownloadError`, `.buildRemoteBootstrapShellCommand`, `CodingKeys`, `AppController`, `SSHCommandBuilder`, `ColabOrchestrator`, `FLXSecureField`, `AppReleaseInfo`, `LoRAModelFamily`, `CodingKeys`, `CodingKeys`, `Coordinator`, `AppUpdateState`, `.run`, `PTYSignal`, `CodingKeys`, `CodingKeys`, `AppUpdateService`, `AppError`?**
  _High betweenness centrality (0.195) - this node is a cross-community bridge._
- **Are the 46 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 46 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.description`, `idle`, `checking` to the rest of the system?**
  _1026 weakly-connected nodes found - possible missing edges._
- **Should `SavedColabAccount` be split into smaller, more focused modules?**
  _Cohesion score 0.08961038961038961 - nodes in this community are weakly interconnected._
- **Why does `AppStringKey` connect `AppStringKey` to `.text`, `BootstrapStage`, `AppStrings`, `LoRATrainingEngine`, `Sendable`?**
  _High betweenness centrality (0.096) - this node is a cross-community bridge._
- **Should `json` be split into smaller, more focused modules?**
  _Cohesion score 0.07692307692307693 - nodes in this community are weakly interconnected._
- **Why does `SwiftUI` connect `SwiftUI` to `AnyFLXBadgeStyle`, `FLXButtonVariant`, `FLXAvatar.swift`, `.telemetryStripBody`, `FLXEmptyStyle.swift`, `.text`, `View`, `FLXProgressViewVariant`, `AnyFLXToggleStyle`, `AnyFLXCollapsibleStyle`, `FLXFormFieldStyle.swift`, `AnyFLXFieldLabelStyle`, `AuthPromptSheet`, `FLXSkeletonStyle.swift`, `FLXTypography`, `FLXTextEditor`, `FLXRadiusScale`, `AnyFLXAvatarStyle`, `FLXItemStyle.swift`, `AppLanguage`, `FLXToggleStyleBody`, `FLXTextField`, `FLXCardStyle.swift`, `View`, `AnyFLXButtonStyle`, `FLXSecureField`, `.init`?**
  _High betweenness centrality (0.072) - this node is a cross-community bridge._