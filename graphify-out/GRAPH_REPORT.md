# Graph Report - ComfyColab  (2026-12-25)

## Corpus Check
- 183 files · ~200,924 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 4809 nodes · 10900 edges · 425 communities (123 shown, 302 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 1182 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `6cd18579`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- MockTunnelFactory
- MockAccountVault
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
- View
- steps
- shutil
- ComfyColab_App/comfycolab/__init__.py
- MockTelemetryHTTPFetcher
- .startSteadyStateMonitoring
- ComfyColab_App/comfycolab/cli.py
- os
- DashboardView
- FLXEmptyStyle.swift
- FLXCard
- StorageHealthSnapshot
- TrainingSetupReport
- ComfyColab_App/tests/test_comfycolab.py
- AppDelegate
- View
- .spawn
- String
- FLXFormFieldStyle.swift
- .stripANSI
- ComfyWebView
- os
- PTYSessionState
- comfyColab_Notebook/comfycolab/downloader.py
- IdleWatchdog
- .establishTunnelAndBootstrap
- AnyFLXAvatarStyle
- PortProbing
- TestHeadlessAndPreMountDrive
- BootstrapStage
- check_secrets.py
- Sendable
- ComfyWebViewModel
- base
- AppSettings
- Package.swift
- OptimizationAdvisorCard
- ModelDownloaderSheet
- LoRATrainingEngine
- FLXCardStyle.swift
- SavedColabAccount
- .testReattachSessionRestoresLoRATrainingModeAndDualForward
- .savedAccountsCard
- CodingKeys
- AppController
- TrainingStudioView
- .activeSessionsCard
- Foundation
- ColabOrchestrator
- FLXSecureField
- targets
- SemanticVersion
- MockAccountVault
- project.yml
- ComfyColab
- TestSSHTailscaleAndLocalConnect
- TestSSHTailscaleAndLocalConnect
- ComfyColabCore
- Coordinator
- .run
- ComfyColabCoreTests
- TestPatchesSecurityAndIdempotency
- FLXAvatarSize
- markdown_sections.py
- TestConfigAndNotebooks
- NotifyingIdleWatchdogAdapter
- AppUpdateService
- remote_bootstrap.sh
- FLXButtonStyleBody
- build_dmg.sh
- build_app.sh
- CodingKeys
- comfycolab
- comfycolab
- AnyFLXBadgeStyle
- MockPTYHandle
- CodingKeys
- comfyColab_Notebook/comfycolab/tunnel.py
- AppReleaseInfo
- AppUpdateError
- LiveDownloadDelegate
- AnyFLXItemMediaStyle
- FLXProgressViewVariant
- AnyFLXToggleStyle
- AnyFLXCollapsibleStyle
- AnyFLXFieldLabelStyle
- .text
- FLXSkeletonStyle.swift
- FLXTypography
- FLXTextEditor
- SwiftUI
- StubAuthCommandRunner
- CodingKeys
- FLXRadiusScale
- View
- Equatable
- TestDriveFS
- FLXItemStyle.swift
- FLXDefaultAvatarStyleBody
- GitHubReleasePayload
- SSHCommandBuilder
- CodingKeys
- Configuration
- WebViewNavigationHelper
- AnyFLXItemTitleStyle
- PTYProcessError
- ColabAuthStatus
- TestConfigAndNotebooks
- LoRAModelFamily
- CodingKeys
- FLXTextField
- CodingKey
- LogConsoleView
- FLXOpacity
- TelemetryService
- EnvironmentValues
- CodingKeys
- TelemetryServiceError
- AppUpdateState
- AppUpdateService.swift
- CodingKeys
- AppStrings
- TestDownloaderAndCuda
- TestPatchesSecurityAndIdempotency
- FLXDefaultItemStyleBody
- URL
- CodingKeys
- CodingKeys
- TestDownloaderAndCuda
- TestStorageAndSymlinks
- TestStorageAndSymlinks
- CodingKeys
- CodingKeys
- CodingKeys
- CodingKeys
- WebViewNavigationDecision
- CodingKeys

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 443 edges
2. `ColabOrchestrator` - 205 edges
3. `AppLanguage` - 75 edges
4. `FLXButton` - 52 edges
5. `FLXComfyCardStyle` - 49 edges
6. `MockTunnelFactory` - 48 edges
7. `FLXCard` - 47 edges
8. `LoRAModelFamily` - 47 edges
9. `AppController` - 47 edges
10. `DriveExplorerView` - 45 edges

## Surprising Connections (you probably didn't know these)
- `.selectedEntry` --references--> `TrainingSetupReport`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/Training/TrainingTemplateGallery.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Models/TrainingStudio.swift
- `testSemanticVersionParsingAndComparison()` --calls--> `SemanticVersion`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Tests/ComfyColabCoreTests/AppUpdateServiceTests.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Services/AppUpdateService.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.report` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/AccountSetupView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `run_start_training_cmd()` --uses--> `TrainingJobError`  [INFERRED]
  ComfyColab_App/comfycolab/cli.py → ComfyColab_App/comfycolab/training.py

## Import Cycles
- None detected.

## Communities (425 total, 302 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.16
Nodes (8): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting, KeychainColabAccountVault

### Community 2 - "MockTunnelFactory"
Cohesion: 0.14
Nodes (18): ColabOrchestratorTests, InMemorySavedAccountStore, LockedRecorder, .events, .sentInputs, .spawnedCommands, MockAuthService, .signOutCount (+10 more)

### Community 3 - "MockAccountVault"
Cohesion: 0.06
Nodes (9): ColabSessionRecord, .canReattach, .name, .stopIdentifier, AsyncSessionDiscovery, CountingSessionDiscovery, .discoverCallCount, InlineIdleWatchdog (+1 more)

### Community 4 - "ComfyColab_App/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (23): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+15 more)

### Community 5 - "AppStringKey"
Cohesion: 0.00
Nodes (437): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+429 more)

### Community 6 - "steps"
Cohesion: 0.09
Nodes (27): jobs, secret-scan, verify-python, verify-swift, python-version, version-dir, name, on (+19 more)

### Community 7 - "DriveFileService"
Cohesion: 0.07
Nodes (21): DriveExplorerView, .actionButtonGroup, .activeTargetDirectory, .body, .connectedExplorer, .inspectorPane, .treePane, FlowActionRow (+13 more)

### Community 8 - "ComfyColab_App/comfycolab/custom_nodes.py"
Cohesion: 0.06
Nodes (28): _compute_requirements_stamp(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url() (+20 more)

### Community 10 - "PreFlightService"
Cohesion: 0.08
Nodes (15): AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL (+7 more)

### Community 11 - "InMemoryTailscaleAuthKeyStore"
Cohesion: 0.12
Nodes (7): InMemoryTailscaleAuthKeyStore, KeychainTailscaleAuthKeyStore, TailscaleAuthKeyStoring, TailscaleSecretStoreError, .errorDescription, keychainFailure, Security

### Community 14 - "PTYOutputParser"
Cohesion: 0.10
Nodes (15): ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYSignal, bootstrapStage, colabAuthRequired (+7 more)

### Community 15 - "ComfyColab_App/tests/test_comfycolab.py"
Cohesion: 0.21
Nodes (16): classify_entry_kind(), delete_entry(), _disk_stats(), DriveFSError, is_protected_rel_path(), list_directory(), make_directory(), move_entry() (+8 more)

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (21): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+13 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "View"
Cohesion: 0.06
Nodes (28): FLXAvatar, FLXAvatarFallback, .body, FLXAvatarGroup, .body, FLXAvatarImage, .body, FLXAvatarMetrics (+20 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "shutil"
Cohesion: 0.09
Nodes (18): build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key(), _sync_remote_outputs_loop() (+10 more)

### Community 21 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.03
Nodes (56): create_compact_nodes_backup(), download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders() (+48 more)

### Community 23 - "MockTelemetryHTTPFetcher"
Cohesion: 0.18
Nodes (3): MockTelemetryHTTPFetcher, .requestedURLs, TelemetryAndWatchdogTests

### Community 24 - ".startSteadyStateMonitoring"
Cohesion: 0.09
Nodes (14): BrowserOpening, ColabSessionDiscovery, CommandTimeoutError, timedOut, CommandTimeoutExecutor, IdleWatchdogMonitoring, LocalHealthProbing, OnceContinuationGate (+6 more)

### Community 26 - "ComfyColab_App/comfycolab/cli.py"
Cohesion: 0.10
Nodes (12): main(), run_cleanup(), run_doctor(), run_download(), run_drive_fs(), run_prepare_training_cmd(), run_serve_headless(), run_serve_training() (+4 more)

### Community 27 - "os"
Cohesion: 0.03
Nodes (67): load_model_subfolders(), mount_google_drive(), _prepare_drive_data_dir(), _collect_cleanup_targets(), _ensure_symlink(), _flatten_directory_safely(), _has_non_excluded_subdirs(), inspect_storage_health() (+59 more)

### Community 29 - "DashboardView"
Cohesion: 0.06
Nodes (25): DashboardSection, account, drive, .id, logs, overview, .symbolName, workspace (+17 more)

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 32 - "FLXCard"
Cohesion: 0.08
Nodes (23): FLXCard, FLXCardContent, .body, FLXCardDescription, FLXCardFooter, .body, FLXCardHeader, .body (+15 more)

### Community 36 - "StorageHealthSnapshot"
Cohesion: 0.06
Nodes (30): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+22 more)

### Community 37 - "TrainingSetupReport"
Cohesion: 0.05
Nodes (36): TrainingTemplateGallery, .draft, .preset, .request, TrainingDraftIssue, emptyDataset, invalidNumbers, invalidSteps (+28 more)

### Community 41 - "View"
Cohesion: 0.06
Nodes (31): Color, AppState, .accentColor, .macroStageIndex, .symbolName, BrandAvatarIconView, .body, FLXComfyCardStyle (+23 more)

### Community 43 - ".spawn"
Cohesion: 0.22
Nodes (3): PTYProcessRunner, LockedCollector, .text

### Community 44 - "String"
Cohesion: 0.09
Nodes (12): GPUType, .vramSpecBadge, String, AppLanguage, .displayName, en, vi, TrainingJobResult (+4 more)

### Community 45 - "FLXFormFieldStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXFormFieldDescriptionStyle, AnyFLXFormFieldErrorStyle, AnyFLXFormFieldStyle, EnvironmentValues, .flxFormFieldDescriptionStyle (+23 more)

### Community 47 - "ComfyWebView"
Cohesion: 0.14
Nodes (9): ComfyWebView, .activeViewModel, .body, .comfyPaneActive, .effectiveRootURL, .glassToolbar, .isTailscaleRouteActive, .reelPaneActive (+1 more)

### Community 50 - "os"
Cohesion: 0.03
Nodes (53): load_model_subfolders(), create_compact_nodes_backup(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head() (+45 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.16
Nodes (3): DarwinPTYHandle, .processIdentifier, PTYSessionState

### Community 58 - "comfyColab_Notebook/comfycolab/downloader.py"
Cohesion: 0.15
Nodes (8): download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), scan_model_folders(), run_downloader_ui(), on_button_click()

### Community 60 - "IdleWatchdog"
Cohesion: 0.15
Nodes (5): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop

### Community 61 - ".establishTunnelAndBootstrap"
Cohesion: 0.10
Nodes (8): ReadinessModeBox, ReadinessProbeGate, TaskBag, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator, PTYHandleProtocol

### Community 62 - "AnyFLXAvatarStyle"
Cohesion: 0.19
Nodes (8): .body, AnyFLXAvatarStyle, EnvironmentValues, .flxAvatarStyle, FLXAvatarStyle, FLXAvatarStyleKey, FLXDefaultAvatarStyle, View

### Community 65 - "PortProbing"
Cohesion: 0.21
Nodes (3): PortProbing, SocketPortProbe, MockPortProbe

### Community 66 - "TestHeadlessAndPreMountDrive"
Cohesion: 0.05
Nodes (3): TestHeadlessAndPreMountDrive, TestRequirementFiltersPixaromaAndBackup, fake_run()

### Community 67 - "BootstrapStage"
Cohesion: 0.06
Nodes (31): AppState, bootstrapping, error, .hasRemoteRuntime, idle, .isActiveSession, preFlight, provisioning (+23 more)

### Community 68 - "check_secrets.py"
Cohesion: 0.14
Nodes (14): Finding, format_findings(), _git_output(), _is_allowed_test_placeholder(), is_forbidden_filename(), _is_test_path(), main(), mask_secret() (+6 more)

### Community 69 - "Sendable"
Cohesion: 0.06
Nodes (35): .batchEntryCount, .isSingleURLValid, DiscoverySource, cli, sessionsJson, DownloadMode, batch, single (+27 more)

### Community 71 - "ComfyWebViewModel"
Cohesion: 0.10
Nodes (6): ComfyWebViewModel, DownloadBannerState, downloading, failed, saved, .zoomPercentageText

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "AppSettings"
Cohesion: 0.09
Nodes (21): .isDrivePathValid, .isSessionNameValid, .isTailscaleHostnameValid, AppSettings, .localPortProbeRange, BootProfile, balanced, custom (+13 more)

### Community 76 - "OptimizationAdvisorCard"
Cohesion: 0.06
Nodes (18): FLXBadge, FLXBadgeVariant, destructive, outline, primary, secondary, .overviewContent, .recentLogsPreviewCard (+10 more)

### Community 77 - "ModelDownloaderSheet"
Cohesion: 0.08
Nodes (19): FLXSecureTextFieldGroup, FLXTextFieldGroup, FLXTextFieldGroupAddon, .body, .toolbarHeader, ModelDownloaderSheet, .accentColor, .currentRequest (+11 more)

### Community 78 - "LoRATrainingEngine"
Cohesion: 0.09
Nodes (23): .emailInitials, WorkspaceViewMode, comfyReel, comfyUI, .id, split, LogFilterLevel, all (+15 more)

### Community 79 - "FLXCardStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXCardDescriptionStyle, AnyFLXCardStyle, AnyFLXCardTitleStyle, EnvironmentValues, .flxCardDescriptionStyle (+23 more)

### Community 80 - "SavedColabAccount"
Cohesion: 0.18
Nodes (4): SavedAccountStoring, SavedColabAccount, .id, UserDefaultsSavedAccountStore

### Community 83 - ".testReattachSessionRestoresLoRATrainingModeAndDualForward"
Cohesion: 0.09
Nodes (10): TrainingJobRequest, LoRATrainingTests, TrainingMockBrowserOpener, TrainingMockCommandRunner, TrainingMockHealthProbe, TrainingMockPortProber, TrainingMockPTYHandle, TrainingMockPTYRunner (+2 more)

### Community 84 - ".savedAccountsCard"
Cohesion: 0.08
Nodes (26): FLXItem, FLXItemActions, .body, FLXItemContent, .body, FLXItemDescription, FLXItemFooter, .body (+18 more)

### Community 91 - "CodingKeys"
Cohesion: 0.10
Nodes (20): CodingKeys, autoCheckForUpdates, bootProfile, driveDataPath, enableOutputToInputSync, enableSageAttention, enableTailscaleHybrid, extraArgs (+12 more)

### Community 92 - "AppController"
Cohesion: 0.05
Nodes (25): AppController, ComfyColabApp, .body, MenuBarStatusLabel, .body, .compactLabel, .iconName, ComfyReelPopoutView (+17 more)

### Community 93 - "TrainingStudioView"
Cohesion: 0.09
Nodes (17): .detailSurface, TrainingStudioProgressPane, .isCompleted, .phase, .stateLabel, .status, TrainingStudioView, .body (+9 more)

### Community 94 - ".activeSessionsCard"
Cohesion: 0.13
Nodes (13): FLXItemGroup, .body, .activeSessionsCard, RemoteSessionItemRow, StopAllSessionsAlertModifier, StopVerificationBannerCard, .body, .resolvedPresentation (+5 more)

### Community 95 - "Foundation"
Cohesion: 0.08
Nodes (11): Combine, testSemanticVersionParsingAndComparison(), BootStageProfilerTests, DriveFileServiceTests, ModelsAndStateTests, MockFetcherError, connectionRefused, CryptoKit (+3 more)

### Community 96 - "ColabOrchestrator"
Cohesion: 0.06
Nodes (16): .accountQuickSwitcherMenuContent, AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted (+8 more)

### Community 98 - "FLXSecureField"
Cohesion: 0.07
Nodes (21): FLXSecureField, .body, .borderColor, .borderWidth, FLXSecureFieldMetrics, .body, .body, AnyFLXTextFieldGroupStyle (+13 more)

### Community 99 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 101 - "MockAccountVault"
Cohesion: 0.12
Nodes (5): MockAccountVault, .activeSessionMarker, .deleteCalls, .restoreCalls, .saveCalls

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
Cohesion: 0.07
Nodes (24): ControlMasterCommandResult, .stderrString, .stdoutString, ControlMasterError, cancelled, controlSocketUnavailable, .errorDescription, ioFailed (+16 more)

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

### Community 116 - "FLXAvatarSize"
Cohesion: 0.16
Nodes (13): FLXAvatarBadge, .body, FLXAvatarGroupCount, .body, FLXAvatarGroupCountBody, .body, FLXAvatarSize, .badgeDiameter (+5 more)

### Community 117 - "markdown_sections.py"
Cohesion: 0.15
Nodes (8): _anchor(), _link_labels(), _main(), replace_section(), SectionCandidate, SectionDiagnostic, SectionReplacementError, validate_section_selector()

### Community 121 - "remote_bootstrap.sh"
Cohesion: 0.42
Nodes (7): detect_active_session_engine(), detect_active_session_mode(), detect_session_meta_state(), emit_training_prepared_marker(), emit_training_session_meta_marker(), server_healthy(), remote_bootstrap.sh script

### Community 122 - "FLXButtonStyleBody"
Cohesion: 0.06
Nodes (24): .body, FLXButtonVariant, ghost, link, outline, primary, secondary, AnyFLXButtonStyle (+16 more)

### Community 125 - "CodingKeys"
Cohesion: 0.17
Nodes (12): CodingKeys, alpha, datasetRelativePath, learningRate, modelFamily, objective, persistHuggingFaceCache, rank (+4 more)

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.12
Nodes (15): .body, AnyFLXBadgeStyle, EnvironmentValues, .flxBadgeStyle, FLXBadgeStyle, FLXBadgeStyleConfiguration, FLXBadgeStyleKey, FLXDefaultBadgeStyle (+7 more)

### Community 132 - "CodingKeys"
Cohesion: 0.22
Nodes (9): CodingKeys, datasets, dirs, drivePath, engine, telemetryPort, templates, venvPython (+1 more)

### Community 133 - "comfyColab_Notebook/comfycolab/tunnel.py"
Cohesion: 0.07
Nodes (23): main(), run_doctor(), enable_tcmalloc(), filter_torch_requirements(), find_tcmalloc_path(), _get_gpu_compute_capability(), get_pytorch_cuda_index_url(), install_comfyui_requirements() (+15 more)

### Community 135 - "AppUpdateError"
Cohesion: 0.20
Nodes (10): AppUpdateError, checksumMismatch, installFailed, invalidBundle, invalidResponse, network, noCompatibleAsset, noPublishedRelease (+2 more)

### Community 298 - "AnyFLXItemMediaStyle"
Cohesion: 0.33
Nodes (4): .body, AnyFLXItemMediaStyle, FLXDefaultItemMediaStyle, FLXItemMediaStyle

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

### Community 305 - ".text"
Cohesion: 0.05
Nodes (45): FLXButton, LiquidGlassContainer, .body, LiquidGlassPalette, AuthPromptSheet, .authURL, .codePlaceholder, .footerActionsView (+37 more)

### Community 306 - "FLXSkeletonStyle.swift"
Cohesion: 0.13
Nodes (13): .body, AnyFLXSkeletonStyle, EnvironmentValues, .flxSkeletonStyle, FLXDefaultSkeletonStyle, FLXDefaultSkeletonStyleBody, .body, .opacity (+5 more)

### Community 307 - "FLXTypography"
Cohesion: 0.11
Nodes (16): FLXFontModifier, FLXTypography, body, callout, caption, caption2, footnote, headline (+8 more)

### Community 309 - "FLXTextEditor"
Cohesion: 0.12
Nodes (12): FLXTextEditor, .baseHeight, .body, .borderColor, .borderWidth, .height, FLXTextEditorMetrics, .textVerticalInset (+4 more)

### Community 310 - "SwiftUI"
Cohesion: 0.13
Nodes (8): AppKit, ComfyColabCore, CoreImage, CoreImage.CIFilterBuiltins, SwiftUI, UniformTypeIdentifiers, UserNotifications, WebKit

### Community 312 - "CodingKeys"
Cohesion: 0.29
Nodes (7): CodingKeys, code, configPath, error, ok, pid, runName

### Community 313 - "FLXRadiusScale"
Cohesion: 0.07
Nodes (17): FLXTheme, EnvironmentValues, .flxTheme, FLXThemeKey, View, FLXTheme, FLXBorderWidth, FLXColorTokens (+9 more)

### Community 314 - "View"
Cohesion: 0.19
Nodes (10): FLXDefaultItemMediaStyleBody, .body, .mediaDiameter, FLXDefaultItemSeparatorStyleBody, .body, FLXItemMediaStyleConfiguration, Content, .body (+2 more)

### Community 315 - "Equatable"
Cohesion: 0.08
Nodes (25): DriveDiskStats, DriveEntryKind, archive, audio, folder, image, model, other (+17 more)

### Community 317 - "FLXItemStyle.swift"
Cohesion: 0.15
Nodes (14): .body, AnyFLXItemSeparatorStyle, FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyle, FLXDefaultItemTitleStyleBody, .body, FLXItemDescriptionStyleConfiguration (+6 more)

### Community 318 - "FLXDefaultAvatarStyleBody"
Cohesion: 0.33
Nodes (5): FLXAvatarStyleConfiguration, Content, .body, FLXDefaultAvatarStyleBody, .body

### Community 321 - "SSHCommandBuilder"
Cohesion: 0.08
Nodes (10): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady (+2 more)

### Community 322 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, driveFreeBytes, driveTotalBytes, nvmeFreeBytes, nvmeTotalBytes

### Community 323 - "Configuration"
Cohesion: 0.16
Nodes (6): .body, AnyFLXItemStyle, FLXDefaultItemStyle, FLXItemStyle, Content, .body

### Community 324 - "WebViewNavigationHelper"
Cohesion: 0.14
Nodes (4): .comfyReelURL, .activeURL, WebViewNavigationHelper, WebViewPolicyTests

### Community 326 - "AnyFLXItemTitleStyle"
Cohesion: 0.24
Nodes (5): .body, AnyFLXItemTitleStyle, FLXDefaultItemTitleStyle, FLXItemTitleStyle, FLXItemTitleStyleKey

### Community 328 - "PTYProcessError"
Cohesion: 0.15
Nodes (8): PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed, invalidUTF8Input, pipeCreationFailed, writeFailed

### Community 330 - "ColabAuthStatus"
Cohesion: 0.13
Nodes (11): ColabAuthStatus, checking, .email, error, .isSignedIn, signedIn, signedOut, unknown (+3 more)

### Community 332 - "LoRAModelFamily"
Cohesion: 0.04
Nodes (53): TrainingManualForm, .compatibleObjectives, .familyBinding, LoRAModality, audioMusic, .id, image, video (+45 more)

### Community 333 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, engine, mode, params, templateID

### Community 334 - "FLXTextField"
Cohesion: 0.19
Nodes (6): FLXTextField, .body, .borderColor, .borderWidth, FLXTextFieldMetrics, .topToolbar

### Community 335 - "CodingKey"
Cohesion: 0.22
Nodes (8): CodingKeys, captionCount, imageCount, path, CodingKeys, browserDownloadURL, name, size

### Community 336 - "LogConsoleView"
Cohesion: 0.10
Nodes (19): FLXEmpty, FLXEmptyContent, .body, FLXEmptyDescription, FLXEmptyHeader, .body, FLXEmptyMedia, FLXEmptyMediaVariant (+11 more)

### Community 340 - "TelemetryService"
Cohesion: 0.25
Nodes (4): TelemetryHTTPFetching, TelemetryService, TelemetryTaskHolder, URLSessionTelemetryFetcher

### Community 360 - "EnvironmentValues"
Cohesion: 0.17
Nodes (10): .body, AnyFLXItemDescriptionStyle, EnvironmentValues, .flxItemDescriptionStyle, .flxItemMediaStyle, .flxItemSeparatorStyle, .flxItemStyle, .flxItemTitleStyle (+2 more)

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

### Community 369 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, engine, id, modelFamily, path

### Community 388 - "FLXDefaultItemStyleBody"
Cohesion: 0.25
Nodes (7): FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding, FLXItemMetrics, FLXItemStyleConfiguration

### Community 392 - "URL"
Cohesion: 0.21
Nodes (4): ColabAuthError, .errorDescription, signOutFailed, ColabAuthServicing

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

### Community 425 - "CodingKeys"
Cohesion: 0.25
Nodes (8): CodingKeys, driveFreeBytes, driveTotalBytes, fetchedAt, nvmeFreeBytes, nvmeTotalBytes, reclaimableJunkBytes, reclaimableJunkCount

### Community 430 - "CodingKeys"
Cohesion: 0.29
Nodes (7): CodingKeys, endpoint, gpu, id, isOrphaned, source, status

### Community 433 - "WebViewNavigationDecision"
Cohesion: 0.33
Nodes (5): WebViewNavigationDecision, allow, cancel, download, openExternally

### Community 435 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, dryRun, freedBytes, removedCount, samplePaths

## Knowledge Gaps
- **1127 isolated node(s):** `.language`, `.isSessionBusy`, `.isPreFlightReady`, `.isSessionReady`, `.isStoppingExistingSession` (+1122 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 2196 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **302 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `String` connect `String` to `MockTunnelFactory`, `MockAccountVault`, `CodingKeys`, `MockPTYHandle`, `AppReleaseInfo`, `DriveFileService`, `AppUpdateError`, `CodingKeys`, `CodingKeys`, `InMemoryTailscaleAuthKeyStore`, `.firstRegexMatch`, `PTYOutputParser`, `View`, `.startSteadyStateMonitoring`, `DashboardView`, `CodingKeys`, `CodingKeys`, `StorageHealthSnapshot`, `TrainingSetupReport`, `AppDelegate`, `View`, `CodingKeys`, `.spawn`, `CodingKeys`, `ComfyWebView`, `.stripANSI`, `.text`, `CodingKeys`, `FLXTextEditor`, `CodingKeys`, `Equatable`, `.establishTunnelAndBootstrap`, `GitHubReleasePayload`, `SSHCommandBuilder`, `CodingKeys`, `BootstrapStage`, `WebViewNavigationHelper`, `Sendable`, `.webView`, `ComfyWebViewModel`, `AppSettings`, `PTYProcessError`, `OptimizationAdvisorCard`, `ModelDownloaderSheet`, `FLXTextField`, `LoRATrainingEngine`, `LogConsoleView`, `LoRAModelFamily`, `CodingKeys`, `.testReattachSessionRestoresLoRATrainingModeAndDualForward`, `.savedAccountsCard`, `CodingKey`, `CodingKeys`, `AppController`, `TrainingStudioView`, `.activeSessionsCard`, `ColabOrchestrator`, `FLXSecureField`, `SemanticVersion`, `MockAccountVault`, `CodingKeys`, `TelemetryServiceError`, `Coordinator`, `AppUpdateState`, `CodingKeys`, `AppStrings`, `.run`, `TelemetryAndWatchdogTests`, `AppUpdateService`, `FLXButtonStyleBody`, `CodingKeys`?**
  _High betweenness centrality (0.173) - this node is a cross-community bridge._
- **Are the 49 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 49 INFERRED edges - model-reasoned connections that need verification._
- **What connects `.language`, `.isSessionBusy`, `.isPreFlightReady` to the rest of the system?**
  _1127 weakly-connected nodes found - possible missing edges._
- **Should `MockTunnelFactory` be split into smaller, more focused modules?**
  _Cohesion score 0.14223002633889376 - nodes in this community are weakly interconnected._
- **Why does `AppStringKey` connect `AppStringKey` to `BootstrapStage`, `LoRATrainingEngine`, `.text`, `AppStrings`, `.testReattachSessionRestoresLoRATrainingModeAndDualForward`?**
  _High betweenness centrality (0.134) - this node is a cross-community bridge._
- **Should `MockAccountVault` be split into smaller, more focused modules?**
  _Cohesion score 0.06184012066365008 - nodes in this community are weakly interconnected._
- **Why does `SwiftUI` connect `SwiftUI` to `AnyFLXBadgeStyle`, `View`, `FLXEmptyStyle.swift`, `FLXCard`, `View`, `FLXProgressViewVariant`, `AnyFLXToggleStyle`, `AnyFLXCollapsibleStyle`, `FLXFormFieldStyle.swift`, `AnyFLXFieldLabelStyle`, `FLXSkeletonStyle.swift`, `FLXTypography`, `FLXTextEditor`, `FLXRadiusScale`, `FLXItemStyle.swift`, `AnyFLXAvatarStyle`, `OptimizationAdvisorCard`, `ModelDownloaderSheet`, `FLXTextField`, `FLXCardStyle.swift`, `LogConsoleView`, `.savedAccountsCard`, `.activeSessionsCard`, `FLXSecureField`, `FLXButtonStyleBody`?**
  _High betweenness centrality (0.068) - this node is a cross-community bridge._