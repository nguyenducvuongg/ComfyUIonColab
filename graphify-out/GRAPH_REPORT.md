# Graph Report - ComfyColab  (2026-12-28)

## Corpus Check
- 169 files · ~196,660 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 4781 nodes · 11044 edges · 434 communities (135 shown, 299 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 1257 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `91a9ff92`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- DriveExplorerView
- MockTunnelFactory
- drive_fs.py
- ComfyColab_App/comfycolab/ssh_tunnel.py
- AppStringKey
- steps
- DriveFileService
- subprocess
- PreFlightService
- MockAccountVault
- PTYOutputParser
- tunnel.py
- Sendable
- common.sh
- View
- steps
- telemetry_agent.py
- .run
- TelemetryService
- DashboardView
- json
- os
- .establishTunnelAndBootstrap
- FLXEmptyStyle.swift
- FLXCard
- .startSteadyStateMonitoring
- OptimizationQuickAction
- TrainingJobDraft
- captioning.py
- AppDelegate
- View
- AppSettings
- TrainingCaptionSection
- FLXFormFieldStyle.swift
- ColabAuthStatus
- ComfyWebView
- subprocess
- PTYSessionState
- comfycolab/__init__.py
- IdleWatchdog
- StubAuthCommandRunner
- AnyFLXAvatarStyle
- SSHCommandBuilder
- TestHeadlessAndPreMountDrive
- BootstrapStage
- check_secrets.py
- ColabSessionRecord
- .streamStdin
- base
- Identifiable
- Package.swift
- AppLanguage
- LogConsoleView
- CodingKeys
- FLXCardStyle.swift
- ModelDownloaderSheet
- LoRATrainingTests
- .savedAccountsCard
- TrainingStudioView
- AppController
- FLXAvatarSize
- SavedColabAccount
- Foundation
- ColabOrchestrator
- FLXSecureField
- targets
- SemanticVersion
- ComfyWebViewModel
- project.yml
- ComfyColab
- ColabComputeUsage
- FLXAvatar.swift
- ComfyColabCore
- Coordinator
- .run
- EnvironmentValues
- ComfyColabCoreTests
- AnyFLXButtonStyle
- CodingKeys
- MockControlMasterExecutor
- TrainingMockPTYHandle
- GPUType
- AppUpdateService
- remote_bootstrap.sh
- FLXButtonStyleBody
- build_dmg.sh
- build_app.sh
- CodingKeys
- comfycolab
- TrainingManualForm
- AnyFLXItemStyle
- AnyFLXBadgeStyle
- URL
- CoreGraphics
- .horizontalPadding
- AppUpdateError
- Error
- AnyFLXItemMediaStyle
- FLXProgressViewVariant
- AnyFLXToggleStyle
- AnyFLXCollapsibleStyle
- CodingKeys
- AnyFLXFieldLabelStyle
- .text
- FLXSkeletonStyle.swift
- FLXTypography
- CodingKey
- ControlMasterError
- SwiftUI
- FLXDefaultAvatarStyleBody
- CodingKeys
- FLXRadiusScale
- CodingKeys
- Equatable
- FLXButtonVariant
- View
- CodingKeys
- AppUpdateService.swift
- InMemoryTailscaleAuthKeyStore
- CodingKeys
- Configuration
- WebViewNavigationHelper
- AppError
- TestSecretScanner
- LockedBytesRecorder
- CodingKeys
- CodingKeys
- LoRAModelFamily
- CodingKeys
- FLXButton
- CodingKeys
- .body
- FLXOpacity
- MockPreFlightCommandRunner
- FLXToggleStyleBody
- CodingKeys
- StorageHealthSnapshot
- CodingKeys
- AppUpdateState
- CodingKeys
- CodingKeys
- AppStrings
- sync_daemon.py
- CodingKeys
- CodingKeys
- XCTestCase
- .jumpToFolder
- FLXDefaultItemStyleBody
- .uploadLocalURLs
- FLXItemStyle.swift
- WebViewNavigationDecision
- ComfyColab_App/comfycolab/storage.py

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 457 edges
2. `ColabOrchestrator` - 223 edges
3. `AppLanguage` - 78 edges
4. `FLXButton` - 53 edges
5. `MockTunnelFactory` - 52 edges
6. `FLXComfyCardStyle` - 50 edges
7. `FLXCard` - 48 edges
8. `DriveExplorerView` - 47 edges
9. `LoRAModelFamily` - 47 edges
10. `AppController` - 45 edges

## Surprising Connections (you probably didn't know these)
- `.body` --calls--> `.content`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/DriveExplorerView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/Training/TrainingStudioView.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.datasetsRoot` --calls--> `TrainingJobDraft`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/Training/TrainingCaptionSection.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Models/TrainingStudio.swift
- `launch_setup()` --indirect_call--> `install_system_dependencies()`  [INFERRED]
  ComfyColab_App/comfycolab/__init__.py → ComfyColab_App/comfycolab/environment.py
- `run_start_training_cmd()` --uses--> `TrainingJobError`  [INFERRED]
  ComfyColab_App/comfycolab/cli.py → ComfyColab_App/comfycolab/training.py

## Import Cycles
- None detected.

## Communities (434 total, 299 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.09
Nodes (11): String, ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting (+3 more)

### Community 1 - "DriveExplorerView"
Cohesion: 0.12
Nodes (7): DriveExplorerView, .actionButtonGroup, .activeTargetDirectory, .inspectorPane, .statusFooterBar, .topToolbar, .treePane

### Community 2 - "MockTunnelFactory"
Cohesion: 0.15
Nodes (18): ColabOrchestratorTests, InMemorySavedAccountStore, LockedRecorder, .events, .sentInputs, .spawnedCommands, MockAuthService, .signOutCount (+10 more)

### Community 3 - "drive_fs.py"
Cohesion: 0.08
Nodes (27): classify_entry_kind(), delete_entry(), _disk_stats(), DriveFSError, _ensure_not_protected_target(), is_protected_rel_path(), list_directory(), make_directory() (+19 more)

### Community 4 - "ComfyColab_App/comfycolab/ssh_tunnel.py"
Cohesion: 0.08
Nodes (25): launch_and_run(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+17 more)

### Community 5 - "AppStringKey"
Cohesion: 0.00
Nodes (451): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+443 more)

### Community 6 - "steps"
Cohesion: 0.10
Nodes (26): jobs, secret-scan, verify-python, verify-swift, python-version, version-dir, name, on (+18 more)

### Community 7 - "DriveFileService"
Cohesion: 0.15
Nodes (11): .connectedExplorer, DriveFileError, cancelled, commandFailed, .errorDescription, invalidPath, invalidPayload, notConnected (+3 more)

### Community 8 - "subprocess"
Cohesion: 0.05
Nodes (30): _compute_requirements_stamp(), create_compact_nodes_backup(), _discover_extra_user_nodes(), ensure_pixaroma_latest(), _ensure_safe_extract_target(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements() (+22 more)

### Community 10 - "PreFlightService"
Cohesion: 0.15
Nodes (8): PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL, .sshDirectoryURL, PreFlightServiceTests

### Community 11 - "MockAccountVault"
Cohesion: 0.05
Nodes (11): AsyncSessionDiscovery, CountingSessionDiscovery, .discoverCallCount, InlineIdleWatchdog, InlineTelemetryMonitor, MockAccountVault, .activeSessionMarker, .deleteCalls (+3 more)

### Community 14 - "PTYOutputParser"
Cohesion: 0.07
Nodes (15): ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYSignal, bootstrapStage, colabAuthRequired (+7 more)

### Community 15 - "tunnel.py"
Cohesion: 0.10
Nodes (9): build_comfyui_launch_args(), cloudflare_tunnel(), _on_line(), _drain_stream(), _launch_detached_server(), show_success_card(), start_tunnel_service(), _terminate_process_gracefully() (+1 more)

### Community 16 - "Sendable"
Cohesion: 0.11
Nodes (12): TrainingJobState, completed, failed, idle, .isActiveWork, syncing, training, ControlMasterExecuting (+4 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "View"
Cohesion: 0.06
Nodes (27): .body, MenuBarStatusLabel, .body, .compactLabel, .iconName, FLXCardFooter, .body, FLXSkeleton (+19 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "telemetry_agent.py"
Cohesion: 0.08
Nodes (21): _is_pid_alive(), _read_pid_file(), _server_alive(), collect_queue_payload(), collect_system_stats(), create_telemetry_server(), do_GET(), _write_json() (+13 more)

### Community 21 - ".run"
Cohesion: 0.14
Nodes (9): AsyncPipeReader, CommandTimeoutError, timedOut, LockedTimeoutState, .didTimeout, PreFlightCommandResult, PreFlightCommandRunning, ProcessEnvironmentBuilder (+1 more)

### Community 23 - "TelemetryService"
Cohesion: 0.05
Nodes (21): SharedEphemeralTelemetrySession, TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryService, TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload (+13 more)

### Community 24 - "DashboardView"
Cohesion: 0.09
Nodes (15): DashboardView, .activeReconnectAttempt, .canShowTelemetry, .dashboardToolbarContent, .detailSurface, .effectiveGPUConfig, .isAccountSwapBlocked, .isPreFlightReady (+7 more)

### Community 26 - "json"
Cohesion: 0.07
Nodes (21): main(), run_auto_caption_cmd(), run_cleanup(), run_doctor(), run_drive_fs(), run_prepare_training_cmd(), run_serve_headless(), run_serve_training() (+13 more)

### Community 27 - "os"
Cohesion: 0.04
Nodes (42): install_system_dependencies(), mount_google_drive(), _prepare_drive_data_dir(), _ensure_symlink(), setup_io_directories(), setup_user_and_workflows(), _atomic_copy(), build_training_job_command() (+34 more)

### Community 29 - ".establishTunnelAndBootstrap"
Cohesion: 0.07
Nodes (14): BrowserOpening, ColabSessionDiscovery, CommandTimeoutExecutor, IdleWatchdogMonitoring, LocalHealthProbing, ReadinessModeBox, ReadinessProbeGate, SessionDiscovering (+6 more)

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 32 - "FLXCard"
Cohesion: 0.07
Nodes (28): FLXBadge, FLXCard, FLXCardContent, .body, FLXCardDescription, FLXCardHeader, .body, FLXCardTitle (+20 more)

### Community 34 - ".startSteadyStateMonitoring"
Cohesion: 0.15
Nodes (6): OnceContinuationGate, TaskBag, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator

### Community 36 - "OptimizationQuickAction"
Cohesion: 0.13
Nodes (12): OptimizationAdvisorCard, OptimizationHint, OptimizationHintSeverity, info, tip, warning, OptimizationQuickAction, applyBootProfile (+4 more)

### Community 37 - "TrainingJobDraft"
Cohesion: 0.04
Nodes (45): TrainingTemplateGallery, .draft, .preset, .request, LoRATrainingEngine, aiToolkit, .displayName, .id (+37 more)

### Community 38 - "captioning.py"
Cohesion: 0.07
Nodes (19): _atomic_write_text(), CaptionJobError, _compose_caption(), _ensure_python_packages(), _florence_caption(), _is_pid_alive(), list_dataset_images(), _load_florence2() (+11 more)

### Community 41 - "View"
Cohesion: 0.10
Nodes (15): Color, AppState, .accentColor, .macroStageIndex, .symbolName, BrandAvatarIconView, .body, FLXComfyCardStyleBody (+7 more)

### Community 43 - "AppSettings"
Cohesion: 0.10
Nodes (14): .languageSwitchPill, SettingsView, .body, .isDrivePathValid, .isFormValid, .isIdleMinutesValid, .isPortValid, .isSessionNameValid (+6 more)

### Community 44 - "TrainingCaptionSection"
Cohesion: 0.12
Nodes (12): TrainingCaptionSection, .canStart, .captionStatus, .datasetsRoot, .isRunning, .isTriggerMissing, .request, AutoCaptionJobResult (+4 more)

### Community 45 - "FLXFormFieldStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXFormFieldDescriptionStyle, AnyFLXFormFieldErrorStyle, AnyFLXFormFieldStyle, EnvironmentValues, .flxFormFieldDescriptionStyle (+23 more)

### Community 46 - "ColabAuthStatus"
Cohesion: 0.12
Nodes (14): ColabAuthError, .errorDescription, signOutFailed, ColabAuthServicing, ColabAuthStatus, checking, .email, error (+6 more)

### Community 47 - "ComfyWebView"
Cohesion: 0.13
Nodes (10): ComfyWebView, .activeViewModel, .body, .comfyPaneActive, .effectiveRootURL, .glassToolbar, .isTailscaleRouteActive, .reelPaneActive (+2 more)

### Community 50 - "subprocess"
Cohesion: 0.11
Nodes (13): clone_or_update_comfyui(), enable_tcmalloc(), ensure_transformers_compatibility(), filter_torch_requirements(), _get_gpu_compute_capability(), get_pytorch_cuda_index_url(), _has_nvidia_gpu(), install_comfyui_requirements() (+5 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.06
Nodes (15): DarwinPTYHandle, .processIdentifier, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed, invalidUTF8Input (+7 more)

### Community 58 - "comfycolab/__init__.py"
Cohesion: 0.05
Nodes (24): run_download(), load_model_subfolders(), download_model_file(), _is_host_in_domain(), _is_safe_custom_filename(), load_or_save_tokens(), normalize_folder_name(), process_batch_text() (+16 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.15
Nodes (6): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop, TelemetryAndWatchdogTests

### Community 61 - "StubAuthCommandRunner"
Cohesion: 0.13
Nodes (4): ColabAuthServiceTests, StubAuthCommandRunner, .invocations, StubTokenProbe

### Community 62 - "AnyFLXAvatarStyle"
Cohesion: 0.19
Nodes (8): .body, AnyFLXAvatarStyle, EnvironmentValues, .flxAvatarStyle, FLXAvatarStyle, FLXAvatarStyleKey, FLXDefaultAvatarStyle, View

### Community 65 - "SSHCommandBuilder"
Cohesion: 0.06
Nodes (15): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady (+7 more)

### Community 66 - "TestHeadlessAndPreMountDrive"
Cohesion: 0.06
Nodes (7): launch_headless(), start_comfyui_and_tunnel(), run_comfyui(), show_ssh_tailscale_card(), _stream_live_output(), TestHeadlessAndPreMountDrive, fake_run()

### Community 67 - "BootstrapStage"
Cohesion: 0.06
Nodes (33): AppState, bootstrapping, error, .hasRemoteRuntime, idle, .isActiveSession, preFlight, provisioning (+25 more)

### Community 68 - "check_secrets.py"
Cohesion: 0.14
Nodes (14): Finding, format_findings(), _git_output(), _is_allowed_test_placeholder(), is_forbidden_filename(), _is_test_path(), main(), mask_secret() (+6 more)

### Community 69 - "ColabSessionRecord"
Cohesion: 0.17
Nodes (7): ColabSessionRecord, .canReattach, .name, .stopIdentifier, DiscoverySource, cli, sessionsJson

### Community 71 - ".streamStdin"
Cohesion: 0.23
Nodes (4): ControlMasterCommandResult, .stderrString, .stdoutString, DataAccumulator

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "Identifiable"
Cohesion: 0.05
Nodes (35): .emailInitials, WorkspaceViewMode, comfyReel, comfyUI, .id, split, LogFilterLevel, all (+27 more)

### Community 76 - "AppLanguage"
Cohesion: 0.06
Nodes (22): GPUType, .vramSpecBadge, RemoteSessionItemRow, StopAllSessionsAlertModifier, StopVerificationBannerCard, .body, .resolvedPresentation, UnlistedAssignmentsCallout (+14 more)

### Community 77 - "LogConsoleView"
Cohesion: 0.14
Nodes (9): FLXSecureTextFieldGroup, FLXTextFieldGroup, FLXTextFieldGroupAddon, .body, LogConsoleView, .body, .filteredEntries, .language (+1 more)

### Community 78 - "CodingKeys"
Cohesion: 0.10
Nodes (20): CodingKeys, autoCheckForUpdates, bootProfile, driveDataPath, enableOutputToInputSync, enableSageAttention, enableTailscaleHybrid, extraArgs (+12 more)

### Community 79 - "FLXCardStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXCardDescriptionStyle, AnyFLXCardStyle, AnyFLXCardTitleStyle, EnvironmentValues, .flxCardDescriptionStyle (+23 more)

### Community 80 - "ModelDownloaderSheet"
Cohesion: 0.07
Nodes (29): LiquidGlassCanvasBackdrop, .body, LiquidGlassPalette, .body, .batchSelectionBar, ModelDownloaderSheet, .accentColor, .batchEntryCount (+21 more)

### Community 83 - "LoRATrainingTests"
Cohesion: 0.07
Nodes (29): CaptionJobState, completed, failed, idle, .isActive, running, CaptionStatusSnapshot, .progressRatio (+21 more)

### Community 84 - ".savedAccountsCard"
Cohesion: 0.07
Nodes (27): FLXItem, FLXItemActions, .body, FLXItemContent, .body, FLXItemDescription, FLXItemFooter, .body (+19 more)

### Community 91 - "TrainingStudioView"
Cohesion: 0.09
Nodes (17): TrainingStudioProgressPane, .body, .isCompleted, .phase, .stateLabel, .status, TrainingStudioView, .body (+9 more)

### Community 92 - "AppController"
Cohesion: 0.07
Nodes (12): AppController, ComfyColabApp, DashboardSection, account, drive, .id, logs, overview (+4 more)

### Community 93 - "FLXAvatarSize"
Cohesion: 0.16
Nodes (13): FLXAvatarBadge, .body, FLXAvatarGroupCount, .body, FLXAvatarGroupCountBody, .body, FLXAvatarSize, .badgeDiameter (+5 more)

### Community 94 - "SavedColabAccount"
Cohesion: 0.19
Nodes (4): SavedAccountStoring, SavedColabAccount, .id, UserDefaultsSavedAccountStore

### Community 95 - "Foundation"
Cohesion: 0.15
Nodes (6): MockFetcherError, connectionRefused, ComfyColabCore, Foundation, UserNotifications, XCTest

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
Cohesion: 0.20
Nodes (3): SemanticVersion, .description, testSemanticVersionParsingAndComparison()

### Community 101 - "ComfyWebViewModel"
Cohesion: 0.11
Nodes (6): ComfyWebViewModel, DownloadBannerState, downloading, failed, saved, .zoomPercentageText

### Community 106 - "project.yml"
Cohesion: 0.22
Nodes (8): macOS, name, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, settings, targets

### Community 107 - "ComfyColab"
Cohesion: 0.25
Nodes (8): dependencies, platform, settings, sources, type, embed, excludes, ComfyColab

### Community 108 - "ColabComputeUsage"
Cohesion: 0.23
Nodes (4): ColabAuthService, ColabComputeUsage, .estimatedHoursRemaining, .formattedCompactSummary

### Community 109 - "FLXAvatar.swift"
Cohesion: 0.16
Nodes (10): FLXAvatar, FLXAvatarFallback, .body, FLXAvatarGroup, .body, FLXAvatarImage, .body, FLXAvatarMetrics (+2 more)

### Community 110 - "ComfyColabCore"
Cohesion: 0.29
Nodes (7): platform, settings, sources, type, sources, path, ComfyColabCore

### Community 111 - "Coordinator"
Cohesion: 0.14
Nodes (4): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator

### Community 112 - ".run"
Cohesion: 0.17
Nodes (7): LockedFlag, .value, ProcessTerminationBox, .wasCancelled, SystemControlMasterExecutor, terminateProcessWithEscalation(), ControlMasterExecutorTests

### Community 113 - "EnvironmentValues"
Cohesion: 0.17
Nodes (10): .body, AnyFLXItemTitleStyle, EnvironmentValues, .flxItemDescriptionStyle, .flxItemMediaStyle, .flxItemSeparatorStyle, .flxItemStyle, .flxItemTitleStyle (+2 more)

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

### Community 115 - "AnyFLXButtonStyle"
Cohesion: 0.24
Nodes (7): .body, AnyFLXButtonStyle, EnvironmentValues, .flxButtonStyleOverride, FLXButtonStyle, FLXButtonStyleOverrideKey, View

### Community 116 - "CodingKeys"
Cohesion: 0.17
Nodes (12): CodingKeys, code, datasetRelPath, error, message, model, ok, pending (+4 more)

### Community 119 - "GPUType"
Cohesion: 0.13
Nodes (13): GPUConfig, .effectiveHighMem, GPUType, a100, .displayName, .fallbackGPU, g4, h100 (+5 more)

### Community 121 - "remote_bootstrap.sh"
Cohesion: 0.42
Nodes (7): detect_active_session_engine(), detect_active_session_mode(), detect_session_meta_state(), emit_training_prepared_marker(), emit_training_session_meta_marker(), server_healthy(), remote_bootstrap.sh script

### Community 122 - "FLXButtonStyleBody"
Cohesion: 0.18
Nodes (8): FLXButtonStyleBody, .backgroundColor, .borderColor, .foregroundColor, .isDestructive, .primaryBackground, .secondaryBackground, .variantForeground

### Community 125 - "CodingKeys"
Cohesion: 0.22
Nodes (9): CodingKeys, autoStopOnComplete, datasetRelativePath, engine, modelFamily, objective, persistHuggingFaceCache, postCompleteGraceMinutes (+1 more)

### Community 129 - "AnyFLXItemStyle"
Cohesion: 0.27
Nodes (4): .body, AnyFLXItemStyle, FLXDefaultItemStyle, FLXItemStyle

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.08
Nodes (20): .body, FLXBadgeVariant, destructive, outline, primary, secondary, AnyFLXBadgeStyle, EnvironmentValues (+12 more)

### Community 131 - "URL"
Cohesion: 0.31
Nodes (3): AppUpdateInstallOutcome, openedDMG, willRelaunch

### Community 132 - "CoreGraphics"
Cohesion: 0.25
Nodes (3): FLXBorderWidth, FLXSpacing, CoreGraphics

### Community 135 - "AppUpdateError"
Cohesion: 0.20
Nodes (10): AppUpdateError, checksumMismatch, installFailed, invalidBundle, invalidResponse, network, noCompatibleAsset, noPublishedRelease (+2 more)

### Community 136 - "Error"
Cohesion: 0.23
Nodes (3): LiveDownloadDelegate, LockedErrorBox, .value

### Community 298 - "AnyFLXItemMediaStyle"
Cohesion: 0.27
Nodes (4): .body, AnyFLXItemMediaStyle, FLXDefaultItemMediaStyle, FLXItemMediaStyle

### Community 299 - "FLXProgressViewVariant"
Cohesion: 0.05
Nodes (28): .body, FLXProgressViewVariant, destructive, primary, secondary, AnyFLXProgressViewStyle, EnvironmentValues, .flxProgressViewStyleOverride (+20 more)

### Community 300 - "AnyFLXToggleStyle"
Cohesion: 0.18
Nodes (7): .body, AnyFLXToggleStyle, EnvironmentValues, .flxToggleStyleOverride, FLXToggleStyle, FLXToggleStyleOverrideKey, View

### Community 301 - "AnyFLXCollapsibleStyle"
Cohesion: 0.09
Nodes (13): FLXCollapsible, .body, .isExpanded, AnyFLXCollapsibleStyle, EnvironmentValues, .flxCollapsibleStyleOverride, FLXCollapsibleMetrics, FLXCollapsibleStyle (+5 more)

### Community 303 - "CodingKeys"
Cohesion: 0.25
Nodes (8): CodingKeys, driveFreeBytes, driveTotalBytes, fetchedAt, nvmeFreeBytes, nvmeTotalBytes, reclaimableJunkBytes, reclaimableJunkCount

### Community 304 - "AnyFLXFieldLabelStyle"
Cohesion: 0.11
Nodes (13): .body, FLXFieldLabelOrientation, horizontal, vertical, AnyFLXFieldLabelStyle, EnvironmentValues, .flxFieldLabelStyleOverride, FLXFieldLabelStyle (+5 more)

### Community 305 - ".text"
Cohesion: 0.05
Nodes (40): FLXProgressView, LiquidGlassContainer, .body, .authStatusBadge, AuthPromptPresentation, colabOAuth, driveMount, .id (+32 more)

### Community 306 - "FLXSkeletonStyle.swift"
Cohesion: 0.13
Nodes (13): .body, AnyFLXSkeletonStyle, EnvironmentValues, .flxSkeletonStyle, FLXDefaultSkeletonStyle, FLXDefaultSkeletonStyleBody, .body, .opacity (+5 more)

### Community 307 - "FLXTypography"
Cohesion: 0.11
Nodes (16): FLXFontModifier, FLXTypography, body, callout, caption, caption2, footnote, headline (+8 more)

### Community 308 - "CodingKey"
Cohesion: 0.22
Nodes (8): CodingKeys, captionCount, imageCount, path, CodingKeys, browserDownloadURL, name, size

### Community 309 - "ControlMasterError"
Cohesion: 0.29
Nodes (7): ControlMasterError, cancelled, controlSocketUnavailable, .errorDescription, ioFailed, spawnFailed, timedOut

### Community 310 - "SwiftUI"
Cohesion: 0.13
Nodes (8): AppKit, FlowActionRow, .body, CoreImage, CoreImage.CIFilterBuiltins, SwiftUI, UniformTypeIdentifiers, WebKit

### Community 311 - "FLXDefaultAvatarStyleBody"
Cohesion: 0.33
Nodes (5): FLXAvatarStyleConfiguration, Content, .body, FLXDefaultAvatarStyleBody, .body

### Community 312 - "CodingKeys"
Cohesion: 0.22
Nodes (9): CodingKeys, datasets, dirs, drivePath, engine, telemetryPort, templates, venvPython (+1 more)

### Community 313 - "FLXRadiusScale"
Cohesion: 0.11
Nodes (14): FLXTheme, EnvironmentValues, .flxTheme, FLXThemeKey, View, FLXTheme, FLXColorTokens, FLXRadiusScale (+6 more)

### Community 314 - "CodingKeys"
Cohesion: 0.20
Nodes (10): CodingKeys, base64, height, kind, mimeType, relPath, sizeBytes, text (+2 more)

### Community 315 - "Equatable"
Cohesion: 0.08
Nodes (28): DriveDiskStats, DriveEntryKind, archive, audio, folder, image, model, other (+20 more)

### Community 316 - "FLXButtonVariant"
Cohesion: 0.25
Nodes (6): FLXButtonVariant, ghost, link, outline, primary, secondary

### Community 317 - "View"
Cohesion: 0.20
Nodes (9): FLXDefaultItemMediaStyleBody, .body, .mediaDiameter, FLXDefaultItemTitleStyleBody, .body, FLXItemMediaStyleConfiguration, Content, .body (+1 more)

### Community 318 - "CodingKeys"
Cohesion: 0.22
Nodes (9): CodingKeys, assets, body, draft, htmlURL, name, prerelease, publishedAt (+1 more)

### Community 319 - "AppUpdateService.swift"
Cohesion: 0.29
Nodes (4): GitHubReleasePayload, Asset, TrustedRedirectSessionDelegate, CryptoKit

### Community 321 - "InMemoryTailscaleAuthKeyStore"
Cohesion: 0.13
Nodes (7): InMemoryTailscaleAuthKeyStore, KeychainTailscaleAuthKeyStore, TailscaleAuthKeyStoring, TailscaleSecretStoreError, .errorDescription, keychainFailure, Security

### Community 322 - "CodingKeys"
Cohesion: 0.25
Nodes (8): CodingKeys, isDir, isProtected, kind, modifiedTs, name, relPath, sizeBytes

### Community 323 - "Configuration"
Cohesion: 0.15
Nodes (8): .body, .body, AnyFLXItemDescriptionStyle, AnyFLXItemSeparatorStyle, FLXDefaultItemDescriptionStyle, FLXDefaultItemSeparatorStyle, FLXItemDescriptionStyle, FLXItemSeparatorStyle

### Community 324 - "WebViewNavigationHelper"
Cohesion: 0.15
Nodes (4): .comfyReelURL, .activeURL, WebViewNavigationHelper, WebViewPolicyTests

### Community 326 - "AppError"
Cohesion: 0.14
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 330 - "CodingKeys"
Cohesion: 0.25
Nodes (8): CodingKeys, activeJobName, currentStep, engine, gpuUtilizationPercent, lastExportedLora, state, totalSteps

### Community 331 - "CodingKeys"
Cohesion: 0.29
Nodes (7): CodingKeys, endpoint, gpu, id, isOrphaned, source, status

### Community 332 - "LoRAModelFamily"
Cohesion: 0.04
Nodes (52): .compatibleObjectives, .familyBinding, LoRAModality, audioMusic, .id, image, video, LoRAModelFamily (+44 more)

### Community 333 - "CodingKeys"
Cohesion: 0.29
Nodes (7): CodingKeys, code, configPath, error, ok, pid, runName

### Community 334 - "FLXButton"
Cohesion: 0.08
Nodes (15): FLXButton, FLXTextField, .body, .borderColor, .borderWidth, FLXTextFieldMetrics, SessionModeCard, .activeTrainingConfig (+7 more)

### Community 335 - "CodingKeys"
Cohesion: 0.14
Nodes (14): CodingKeys, alpha, autoStopOnComplete, datasetRelativePath, learningRate, modelFamily, objective, persistHuggingFaceCache (+6 more)

### Community 336 - ".body"
Cohesion: 0.12
Nodes (20): FLXEmpty, FLXEmptyContent, .body, FLXEmptyDescription, FLXEmptyHeader, .body, FLXEmptyMedia, FLXEmptyMediaVariant (+12 more)

### Community 340 - "MockPreFlightCommandRunner"
Cohesion: 0.40
Nodes (3): MockPreFlightCommandRunner, .invocations, RecordedInvocation

### Community 360 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, datasetRelPath, model, overwrite, triggerWord

### Community 361 - "StorageHealthSnapshot"
Cohesion: 0.15
Nodes (6): OptimizationAdvisor, StorageCleanupResult, StorageHealthSnapshot, .driveUsedRatio, .nvmeUsedRatio, OptimizationAdvisorTests

### Community 362 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, driveFreeBytes, driveTotalBytes, nvmeFreeBytes, nvmeTotalBytes

### Community 367 - "AppUpdateState"
Cohesion: 0.19
Nodes (10): AppReleaseInfo, AppUpdateState, available, checking, downloading, failed, idle, installing (+2 more)

### Community 368 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, engine, mode, params, templateID

### Community 369 - "CodingKeys"
Cohesion: 0.20
Nodes (10): CodingKeys, current, datasetRelPath, done, error, failed, model, skipped (+2 more)

### Community 371 - "sync_daemon.py"
Cohesion: 0.11
Nodes (14): patch_comfyreel_sqlite(), run_sync_daemons(), _sqlite_files_signature(), start_comfyreel_sqlite_sync_daemon(), _sync_worker(), start_custom_nodes_backup_daemon(), _sync_worker(), start_detached_sync_daemons() (+6 more)

### Community 372 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, dryRun, freedBytes, removedCount, samplePaths

### Community 374 - "CodingKeys"
Cohesion: 0.40
Nodes (5): CodingKeys, engine, id, modelFamily, path

### Community 388 - "FLXDefaultItemStyleBody"
Cohesion: 0.20
Nodes (9): FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding, FLXItemMetrics, FLXItemStyleConfiguration, Content (+1 more)

### Community 394 - "FLXItemStyle.swift"
Cohesion: 0.20
Nodes (12): FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyleBody, .body, FLXItemDescriptionStyleConfiguration, FLXItemDescriptionStyleKey, FLXItemMediaStyleKey, FLXItemSeparatorStyleConfiguration (+4 more)

### Community 397 - "WebViewNavigationDecision"
Cohesion: 0.33
Nodes (5): WebViewNavigationDecision, allow, cancel, download, openExternally

### Community 411 - "ComfyColab_App/comfycolab/storage.py"
Cohesion: 0.11
Nodes (8): cleanup_junk_and_caches(), _collect_cleanup_targets(), _flatten_directory_safely(), _has_non_excluded_subdirs(), inspect_storage_health(), _is_junk_filename(), migrate_and_flatten_storage(), TestStorageAndSymlinks

## Knowledge Gaps
- **1187 isolated node(s):** `overview`, `workspace`, `drive`, `account`, `logs` (+1182 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 2134 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **299 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `String` connect `SavedColabAccount` to `DriveExplorerView`, `MockTunnelFactory`, `DriveFileService`, `PreFlightService`, `MockAccountVault`, `PTYOutputParser`, `Sendable`, `View`, `.run`, `TelemetryService`, `DashboardView`, `.establishTunnelAndBootstrap`, `.startSteadyStateMonitoring`, `OptimizationQuickAction`, `TrainingJobDraft`, `AppDelegate`, `View`, `AppSettings`, `TrainingCaptionSection`, `ColabAuthStatus`, `ComfyWebView`, `PTYSessionState`, `StubAuthCommandRunner`, `SSHCommandBuilder`, `BootstrapStage`, `ColabSessionRecord`, `.streamStdin`, `Identifiable`, `AppLanguage`, `LogConsoleView`, `CodingKeys`, `ModelDownloaderSheet`, `LoRATrainingTests`, `.savedAccountsCard`, `TrainingStudioView`, `AppController`, `SavedColabAccount`, `ColabOrchestrator`, `FLXSecureField`, `SemanticVersion`, `ComfyWebViewModel`, `ColabComputeUsage`, `FLXAvatar.swift`, `Coordinator`, `.run`, `CodingKeys`, `MockControlMasterExecutor`, `TrainingMockPTYHandle`, `GPUType`, `AppUpdateService`, `CodingKeys`, `TrainingManualForm`, `URL`, `AppUpdateError`, `FLXProgressViewVariant`, `CodingKeys`, `.text`, `CodingKey`, `ControlMasterError`, `CodingKeys`, `CodingKeys`, `Equatable`, `CodingKeys`, `AppUpdateService.swift`, `InMemoryTailscaleAuthKeyStore`, `CodingKeys`, `WebViewNavigationHelper`, `AppError`, `.webView`, `CodingKeys`, `CodingKeys`, `LoRAModelFamily`, `CodingKeys`, `FLXButton`, `CodingKeys`, `MockPreFlightCommandRunner`, `CodingKeys`, `StorageHealthSnapshot`, `CodingKeys`, `AppUpdateState`, `CodingKeys`, `CodingKeys`, `AppStrings`, `CodingKeys`, `CodingKeys`, `.jumpToFolder`, `.uploadLocalURLs`?**
  _High betweenness centrality (0.249) - this node is a cross-community bridge._
- **Are the 56 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 56 INFERRED edges - model-reasoned connections that need verification._
- **What connects `overview`, `workspace`, `drive` to the rest of the system?**
  _1187 weakly-connected nodes found - possible missing edges._
- **Should `SavedColabAccount` be split into smaller, more focused modules?**
  _Cohesion score 0.08552188552188553 - nodes in this community are weakly interconnected._
- **Why does `SwiftUI` connect `SwiftUI` to `TrainingManualForm`, `AnyFLXBadgeStyle`, `FLXItemStyle.swift`, `FLXEmptyStyle.swift`, `FLXCard`, `TrainingJobDraft`, `View`, `FLXProgressViewVariant`, `AnyFLXToggleStyle`, `AnyFLXCollapsibleStyle`, `FLXFormFieldStyle.swift`, `AppSettings`, `AnyFLXFieldLabelStyle`, `TrainingCaptionSection`, `FLXSkeletonStyle.swift`, `FLXTypography`, `FLXRadiusScale`, `FLXButtonVariant`, `AnyFLXAvatarStyle`, `Identifiable`, `AppLanguage`, `LogConsoleView`, `FLXButton`, `FLXCardStyle.swift`, `.body`, `.savedAccountsCard`, `TrainingStudioView`, `AppController`, `FLXSecureField`, `FLXToggleStyleBody`, `FLXAvatar.swift`, `AnyFLXButtonStyle`?**
  _High betweenness centrality (0.084) - this node is a cross-community bridge._
- **Should `DriveExplorerView` be split into smaller, more focused modules?**
  _Cohesion score 0.125 - nodes in this community are weakly interconnected._
- **Why does `AppStringKey` connect `AppStringKey` to `BootstrapStage`, `Identifiable`, `Sendable`, `.text`, `AppStrings`?**
  _High betweenness centrality (0.081) - this node is a cross-community bridge._