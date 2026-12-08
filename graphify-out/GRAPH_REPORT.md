# Graph Report - ComfyColab  (2026-12-08)

## Corpus Check
- 138 files · ~142,358 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 3531 nodes · 7566 edges · 375 communities (100 shown, 275 thin omitted)
- Extraction: 88% EXTRACTED · 12% INFERRED · 0% AMBIGUOUS · INFERRED: 875 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `902c1572`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- ComfyColab_App/scripts/local_connect.py
- subprocess
- ComfyColab_App/tests/test_comfycolab.py
- ComfyColab_App/comfycolab/ssh_tunnel.py
- AppStringKey
- steps
- MockPTYHandle
- shutil
- PreFlightService
- .text
- PTYOutputParser
- String
- comfyColab_Notebook/comfycolab/ssh_tunnel.py
- common.sh
- ColabOrchestrator
- steps
- ComfyColab_App/comfycolab/sync_daemon.py
- comfyColab_Notebook/comfycolab/tunnel.py
- DashboardView
- .init
- AppLanguage
- Error
- FLXEmptyStyle.swift
- AuthPromptSheet
- WebViewNavigationHelper
- ColabAuthStatus
- markdown_sections.py
- Coordinator
- AppDelegate
- View
- ColabSessionRecord
- comfyColab_Notebook/tests/test_comfycolab.py
- FLXFormFieldStyle.swift
- ColabAuthService
- FLXButton
- shutil
- PTYSessionState
- ComfyColab_App/comfycolab/__init__.py
- IdleWatchdog
- StubAuthCommandRunner
- FLXAvatarSize
- AppUpdateState
- SSHCommandBuilder
- ComfyColab_App/comfycolab/tunnel.py
- AppState
- Sendable
- ModelDownloadRequest
- TelemetrySnapshot
- base
- AppSettings
- Package.swift
- TelemetryService
- GPUType
- .activeSessionsCard
- FLXCardStyle.swift
- ModelDownloaderSheet
- AppError
- View
- CodingKeys
- AppController
- FLXCard
- AppLanguage
- TelemetryServiceError
- FLXSecureField
- targets
- .findAvailablePort
- MockAuthService
- project.yml
- ComfyColab
- TestSSHTailscaleAndLocalConnect
- TestSSHTailscaleAndLocalConnect
- ComfyColabCore
- LockedCollector
- TestRequirementFiltersPixaromaAndBackup
- TestRequirementFiltersPixaromaAndBackup
- ComfyColabCoreTests
- TestConfigAndNotebooks
- TestDownloaderAndCuda
- TestStorageAndSymlinks
- TestConfigAndNotebooks
- TestStorageAndSymlinks
- BootstrapStage
- remote_bootstrap.sh
- TestDownloaderAndCuda
- build_dmg.sh
- build_app.sh
- comfycolab
- comfycolab
- AnyFLXBadgeStyle
- os
- ModelDownloadError
- AnyFLXItemDescriptionStyle
- AppUpdateService
- FLXProgressViewVariant
- AnyFLXItemSeparatorStyle
- AnyFLXCollapsibleStyle
- FLXRadiusScale
- AppReleaseInfo
- AnyFLXFieldLabelStyle
- LogConsoleView
- FLXSkeletonStyle.swift
- FLXTypography
- .raceTunnelReadinessOrExit
- FLXTextEditor
- SwiftUI
- FLXDefaultItemMediaStyleBody
- CodingKeys
- FLXTheme
- Foundation
- FLXDefaultItemStyleBody
- View
- FLXButtonStyleBody
- FLXTextField
- AppUpdateError
- AnyView
- Configuration
- AnyFLXItemStyle
- .navigationDecision
- AppUpdateService.swift
- AnyFLXItemTitleStyle
- WebViewNavigationDecision
- AppStrings
- CoreGraphics
- MockTelemetryHTTPFetcher
- ModelsAndStateTests
- EnvironmentValues
- FLXOpacity
- Equatable

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 287 edges
2. `ColabOrchestrator` - 141 edges
3. `DashboardView` - 46 edges
4. `MockTunnelFactory` - 45 edges
5. `AppController` - 41 edges
6. `AppLanguage` - 39 edges
7. `TelemetrySnapshot` - 38 edges
8. `ColabOrchestratorTests` - 37 edges
9. `FLXComfyCardStyle` - 35 edges
10. `FLXButton` - 35 edges

## Surprising Connections (you probably didn't know these)
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `testSemanticVersionParsingAndComparison()` --calls--> `SemanticVersion`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Tests/ComfyColabCoreTests/AppUpdateServiceTests.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Services/AppUpdateService.swift
- `launch_setup()` --indirect_call--> `clone_or_update_comfyui()`  [INFERRED]
  ComfyColab_App/comfycolab/__init__.py → ComfyColab_App/comfycolab/environment.py
- `.report` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/AccountSetupView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.metricsCard` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift

## Import Cycles
- None detected.

## Communities (375 total, 275 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.16
Nodes (8): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting, KeychainColabAccountVault

### Community 1 - "ComfyColab_App/scripts/local_connect.py"
Cohesion: 0.10
Nodes (16): build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key(), _sync_remote_outputs_loop() (+8 more)

### Community 2 - "subprocess"
Cohesion: 0.11
Nodes (13): main(), run_doctor(), clone_or_update_comfyui(), enable_tcmalloc(), ensure_transformers_compatibility(), filter_torch_requirements(), find_tcmalloc_path(), _get_gpu_compute_capability() (+5 more)

### Community 4 - "ComfyColab_App/comfycolab/ssh_tunnel.py"
Cohesion: 0.08
Nodes (22): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+14 more)

### Community 5 - "AppStringKey"
Cohesion: 0.01
Nodes (281): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+273 more)

### Community 6 - "steps"
Cohesion: 0.10
Nodes (20): jobs, verify-python, python-version, version-dir, name, on, pull_request, push (+12 more)

### Community 7 - "MockPTYHandle"
Cohesion: 0.09
Nodes (4): TelemetryMonitoring, InlineIdleWatchdog, InlineTelemetryMonitor, MockPTYHandle

### Community 8 - "shutil"
Cohesion: 0.05
Nodes (35): _compute_requirements_stamp(), create_compact_nodes_backup(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url() (+27 more)

### Community 10 - "PreFlightService"
Cohesion: 0.08
Nodes (15): AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL (+7 more)

### Community 11 - ".text"
Cohesion: 0.09
Nodes (22): FLXAvatar, FLXAvatarFallback, .body, FLXProgressView, LiquidGlassFormatters, AccountSetupView, .authDetailBody, .authStatusBadge (+14 more)

### Community 14 - "PTYOutputParser"
Cohesion: 0.13
Nodes (6): ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYOutputParserTests

### Community 15 - "String"
Cohesion: 0.11
Nodes (8): GPUType, .vramSpecBadge, String, MockAccountVault, .activeSessionMarker, .deleteCalls, .restoreCalls, .saveCalls

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (21): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+13 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "ColabOrchestrator"
Cohesion: 0.19
Nodes (16): ColabOrchestrator, .canForceStopRemoteRuntime, ColabOrchestratorTests, LockedRecorder, .events, .sentInputs, .spawnedCommands, MockBrowserOpener (+8 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "ComfyColab_App/comfycolab/sync_daemon.py"
Cohesion: 0.12
Nodes (13): _is_pid_alive(), _read_pid_file(), run_sync_daemons(), _server_alive(), start_comfyreel_sqlite_sync_daemon(), _sync_worker(), start_detached_sync_daemons(), start_output_to_input_sync_daemon() (+5 more)

### Community 21 - "comfyColab_Notebook/comfycolab/tunnel.py"
Cohesion: 0.09
Nodes (16): launch_and_run(), start_comfyui_and_tunnel(), stop_ssh_tunnel_processes(), build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream() (+8 more)

### Community 23 - "DashboardView"
Cohesion: 0.08
Nodes (17): FLXSkeleton, DashboardView, .activeReconnectAttempt, .body, .canShowTelemetry, .hardwareAndPreferencesGrid, .heroSubtitleView, .isAccountSwapBlocked (+9 more)

### Community 26 - "AppLanguage"
Cohesion: 0.10
Nodes (18): DashboardSection, account, .id, logs, overview, .symbolName, workspace, .emailInitials (+10 more)

### Community 29 - "Error"
Cohesion: 0.18
Nodes (4): LiveDownloadDelegate, OnceContinuationGate, MockFetcherError, connectionRefused

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 32 - "AuthPromptSheet"
Cohesion: 0.09
Nodes (18): AuthPromptPresentation, colabOAuth, driveMount, .id, AuthPromptSheet, .authURL, .codePlaceholder, .footerActionsView (+10 more)

### Community 35 - "ColabAuthStatus"
Cohesion: 0.12
Nodes (13): ColabAuthError, .errorDescription, signOutFailed, ColabAuthStatus, checking, .email, error, .isSignedIn (+5 more)

### Community 36 - "markdown_sections.py"
Cohesion: 0.14
Nodes (8): _anchor(), _link_labels(), _main(), replace_section(), SectionCandidate, SectionDiagnostic, SectionReplacementError, validate_section_selector()

### Community 37 - "Coordinator"
Cohesion: 0.14
Nodes (4): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator

### Community 39 - "AppDelegate"
Cohesion: 0.13
Nodes (3): AppDelegate, AppNotificationDispatcher, UserNotifications

### Community 41 - "View"
Cohesion: 0.07
Nodes (29): Color, BrandAvatarIconView, .body, FLXComfyCardStyleBody, .body, LiquidGlassCanvasBackdrop, .body, LiquidGlassChromeModifier (+21 more)

### Community 43 - "ColabSessionRecord"
Cohesion: 0.16
Nodes (7): ColabSessionRecord, .name, SessionDiscovering, AsyncSessionDiscovery, CountingSessionDiscovery, .discoverCallCount, MockSessionDiscovery

### Community 45 - "FLXFormFieldStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXFormFieldDescriptionStyle, AnyFLXFormFieldErrorStyle, AnyFLXFormFieldStyle, EnvironmentValues, .flxFormFieldDescriptionStyle (+23 more)

### Community 46 - "ColabAuthService"
Cohesion: 0.17
Nodes (6): ColabAuthService, ColabAuthServicing, ColabComputeUsage, .estimatedHoursRemaining, .formattedCompactSummary, CommandTimeoutExecutor

### Community 47 - "FLXButton"
Cohesion: 0.10
Nodes (14): FLXButton, ComfyWebView, .activeViewModel, .body, .comfyPaneActive, .glassToolbar, .reelPaneActive, .webSurface (+6 more)

### Community 50 - "shutil"
Cohesion: 0.05
Nodes (29): _compute_requirements_stamp(), create_compact_nodes_backup(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url() (+21 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.09
Nodes (12): DarwinPTYHandle, .processIdentifier, PTYHandleProtocol, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed (+4 more)

### Community 58 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.04
Nodes (31): main(), run_doctor(), run_download(), run_serve_headless(), run_sync_daemons_cmd(), load_model_subfolders(), download_model_file(), load_or_save_tokens() (+23 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.16
Nodes (5): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop

### Community 61 - "StubAuthCommandRunner"
Cohesion: 0.16
Nodes (4): ColabAuthServiceTests, StubAuthCommandRunner, .invocations, StubTokenProbe

### Community 62 - "FLXAvatarSize"
Cohesion: 0.06
Nodes (31): .body, FLXAvatarBadge, .body, FLXAvatarGroup, .body, FLXAvatarGroupCount, .body, FLXAvatarGroupCountBody (+23 more)

### Community 64 - "AppUpdateState"
Cohesion: 0.20
Nodes (9): AppUpdateState, available, checking, downloading, failed, idle, installing, openedInstaller (+1 more)

### Community 66 - "ComfyColab_App/comfycolab/tunnel.py"
Cohesion: 0.05
Nodes (19): launch_and_run(), launch_headless(), start_comfyui_and_tunnel(), build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream() (+11 more)

### Community 67 - "AppState"
Cohesion: 0.12
Nodes (13): AppState, bootstrapping, error, .hasRemoteRuntime, idle, .isActiveSession, preFlight, provisioning (+5 more)

### Community 68 - "Sendable"
Cohesion: 0.10
Nodes (15): SavedAccountStoring, SavedColabAccount, .id, UserDefaultsSavedAccountStore, BrowserOpening, ColabSessionDiscovery, CommandTimeoutError, timedOut (+7 more)

### Community 69 - "ModelDownloadRequest"
Cohesion: 0.22
Nodes (8): DiscoverySource, cli, sessionsJson, DownloadMode, batch, single, ModelDownloadRequest, .isValid

### Community 71 - "TelemetrySnapshot"
Cohesion: 0.13
Nodes (12): TelemetrySnapshot, .hasActiveQueueWork, .ramUsageRatio, .vramUsageRatio, .ramTotalGB, .ramTotalMB, .ramUsedGB, .ramUsedMB (+4 more)

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "AppSettings"
Cohesion: 0.11
Nodes (13): .languageSwitchPill, SettingsView, .body, .isDrivePathValid, .isFormValid, .isIdleMinutesValid, .isPortValid, .isSessionNameValid (+5 more)

### Community 76 - "TelemetryService"
Cohesion: 0.19
Nodes (4): TelemetryHTTPFetching, TelemetryService, TelemetryTaskHolder, URLSessionTelemetryFetcher

### Community 77 - "GPUType"
Cohesion: 0.17
Nodes (9): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+1 more)

### Community 78 - ".activeSessionsCard"
Cohesion: 0.12
Nodes (15): FLXEmpty, FLXEmptyContent, .body, FLXEmptyDescription, FLXEmptyHeader, .body, FLXEmptyMedia, FLXEmptyMediaVariant (+7 more)

### Community 79 - "FLXCardStyle.swift"
Cohesion: 0.08
Nodes (30): .body, .body, AnyFLXCardDescriptionStyle, AnyFLXCardStyle, AnyFLXCardTitleStyle, EnvironmentValues, .flxCardDescriptionStyle, .flxCardStyle (+22 more)

### Community 80 - "ModelDownloaderSheet"
Cohesion: 0.12
Nodes (14): ModelDownloaderSheet, .accentColor, .batchEntryCount, .currentRequest, .headerView, .isFilenameValid, .isFolderValid, .isFormValid (+6 more)

### Community 83 - "AppError"
Cohesion: 0.14
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 84 - "View"
Cohesion: 0.06
Nodes (28): FLXItem, FLXItemActions, .body, FLXItemContent, .body, FLXItemDescription, FLXItemFooter, .body (+20 more)

### Community 91 - "CodingKeys"
Cohesion: 0.14
Nodes (14): CodingKeys, autoCheckForUpdates, driveDataPath, enableOutputToInputSync, extraArgs, idleStopMinutes, installComfyReel, installVideoNodes (+6 more)

### Community 92 - "AppController"
Cohesion: 0.10
Nodes (4): AppController, ComfyColabApp, NotifyingIdleWatchdogAdapter, .report

### Community 93 - "FLXCard"
Cohesion: 0.08
Nodes (30): FLXBadge, FLXCard, FLXCardContent, .body, FLXCardDescription, .body, FLXCardFooter, .body (+22 more)

### Community 94 - "AppLanguage"
Cohesion: 0.08
Nodes (20): .body, MenuBarStatusLabel, .body, .compactLabel, .iconName, AppState, .accentColor, .macroStageIndex (+12 more)

### Community 95 - "TelemetryServiceError"
Cohesion: 0.15
Nodes (5): TelemetryHTTPResponse, TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload

### Community 98 - "FLXSecureField"
Cohesion: 0.06
Nodes (21): FLXSecureField, .body, .borderColor, .borderWidth, FLXSecureFieldMetrics, FLXSecureTextFieldGroup, .body, AnyFLXTextFieldGroupStyle (+13 more)

### Community 99 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 106 - "project.yml"
Cohesion: 0.22
Nodes (8): macOS, name, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, settings, targets

### Community 107 - "ComfyColab"
Cohesion: 0.25
Nodes (8): dependencies, platform, settings, sources, type, embed, excludes, ComfyColab

### Community 110 - "ComfyColabCore"
Cohesion: 0.29
Nodes (7): platform, settings, sources, type, sources, path, ComfyColabCore

### Community 111 - "LockedCollector"
Cohesion: 0.21
Nodes (3): PTYProcessRunner, LockedCollector, .text

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

### Community 120 - "BootstrapStage"
Cohesion: 0.17
Nodes (11): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+3 more)

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.08
Nodes (20): .body, FLXBadgeVariant, destructive, outline, primary, secondary, AnyFLXBadgeStyle, EnvironmentValues (+12 more)

### Community 133 - "os"
Cohesion: 0.08
Nodes (21): load_model_subfolders(), download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders() (+13 more)

### Community 134 - "ModelDownloadError"
Cohesion: 0.22
Nodes (8): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady

### Community 135 - "AnyFLXItemDescriptionStyle"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemDescriptionStyle, FLXDefaultItemDescriptionStyle, FLXItemDescriptionStyle, FLXItemDescriptionStyleKey

### Community 299 - "FLXProgressViewVariant"
Cohesion: 0.09
Nodes (16): .body, FLXProgressViewVariant, destructive, primary, secondary, AnyFLXProgressViewStyle, EnvironmentValues, .flxProgressViewStyleOverride (+8 more)

### Community 300 - "AnyFLXItemSeparatorStyle"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemSeparatorStyle, FLXDefaultItemSeparatorStyle, FLXItemSeparatorStyle, FLXItemSeparatorStyleKey

### Community 301 - "AnyFLXCollapsibleStyle"
Cohesion: 0.09
Nodes (13): FLXCollapsible, .body, .isExpanded, AnyFLXCollapsibleStyle, EnvironmentValues, .flxCollapsibleStyleOverride, FLXCollapsibleMetrics, FLXCollapsibleStyle (+5 more)

### Community 302 - "FLXRadiusScale"
Cohesion: 0.20
Nodes (8): FLXTheme, FLXRadiusScale, .full, .lg, .md, .sm, .xl, .xxl

### Community 303 - "AppReleaseInfo"
Cohesion: 0.29
Nodes (3): AppReleaseInfo, SemanticVersion, .description

### Community 304 - "AnyFLXFieldLabelStyle"
Cohesion: 0.11
Nodes (13): .body, FLXFieldLabelOrientation, horizontal, vertical, AnyFLXFieldLabelStyle, EnvironmentValues, .flxFieldLabelStyleOverride, FLXFieldLabelStyle (+5 more)

### Community 305 - "LogConsoleView"
Cohesion: 0.16
Nodes (10): FLXTextFieldGroup, .body, FLXTextFieldGroupAddon, .body, LogConsoleView, .body, .filteredEntries, .language (+2 more)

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
Cohesion: 0.22
Nodes (5): AppKit, Combine, ComfyColabCore, SwiftUI, WebKit

### Community 311 - "FLXDefaultItemMediaStyleBody"
Cohesion: 0.29
Nodes (6): FLXDefaultItemMediaStyleBody, .body, .mediaDiameter, FLXItemMediaStyleConfiguration, Content, .body

### Community 312 - "CodingKeys"
Cohesion: 0.13
Nodes (15): GitHubReleasePayload, Asset, CodingKeys, browserDownloadURL, name, size, CodingKeys, assets (+7 more)

### Community 313 - "FLXTheme"
Cohesion: 0.21
Nodes (6): FLXTheme, EnvironmentValues, .flxTheme, FLXThemeKey, View, FLXColorTokens

### Community 314 - "Foundation"
Cohesion: 0.24
Nodes (5): testSemanticVersionParsingAndComparison(), CryptoKit, Darwin, Foundation, XCTest

### Community 316 - "FLXDefaultItemStyleBody"
Cohesion: 0.25
Nodes (7): FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding, FLXItemMetrics, FLXItemStyleConfiguration

### Community 317 - "View"
Cohesion: 0.23
Nodes (10): FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyleBody, .body, FLXDefaultItemTitleStyleBody, .body, FLXItemDescriptionStyleConfiguration, FLXItemSeparatorStyleConfiguration (+2 more)

### Community 318 - "FLXButtonStyleBody"
Cohesion: 0.06
Nodes (23): .body, FLXButtonVariant, ghost, link, outline, primary, secondary, AnyFLXButtonStyle (+15 more)

### Community 319 - "FLXTextField"
Cohesion: 0.21
Nodes (5): FLXTextField, .body, .borderColor, .borderWidth, FLXTextFieldMetrics

### Community 320 - "AppUpdateError"
Cohesion: 0.20
Nodes (10): AppUpdateError, checksumMismatch, installFailed, invalidBundle, invalidResponse, network, noCompatibleAsset, noPublishedRelease (+2 more)

### Community 322 - "Configuration"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemMediaStyle, FLXDefaultItemMediaStyle, FLXItemMediaStyle, FLXItemMediaStyleKey

### Community 323 - "AnyFLXItemStyle"
Cohesion: 0.24
Nodes (5): .body, AnyFLXItemStyle, FLXDefaultItemStyle, FLXItemStyle, FLXItemStyleKey

### Community 325 - "AppUpdateService.swift"
Cohesion: 0.29
Nodes (4): AppUpdateInstallOutcome, openedDMG, willRelaunch, TrustedRedirectSessionDelegate

### Community 326 - "AnyFLXItemTitleStyle"
Cohesion: 0.29
Nodes (5): .body, AnyFLXItemTitleStyle, FLXDefaultItemTitleStyle, FLXItemTitleStyle, FLXItemTitleStyleKey

### Community 327 - "WebViewNavigationDecision"
Cohesion: 0.33
Nodes (5): WebViewNavigationDecision, allow, cancel, download, openExternally

### Community 330 - "CoreGraphics"
Cohesion: 0.25
Nodes (3): FLXBorderWidth, FLXSpacing, CoreGraphics

### Community 331 - "MockTelemetryHTTPFetcher"
Cohesion: 0.20
Nodes (3): MockTelemetryHTTPFetcher, .requestedURLs, TelemetryAndWatchdogTests

### Community 334 - "EnvironmentValues"
Cohesion: 0.33
Nodes (6): EnvironmentValues, .flxItemDescriptionStyle, .flxItemMediaStyle, .flxItemSeparatorStyle, .flxItemStyle, .flxItemTitleStyle

### Community 359 - "Equatable"
Cohesion: 0.12
Nodes (16): DownloadBannerState, downloading, failed, saved, OpenMode, embeddedWebView, externalBrowser, DrivePromptKind (+8 more)

## Knowledge Gaps
- **704 isolated node(s):** `overview`, `workspace`, `account`, `logs`, `.id` (+699 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 1578 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **275 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AppStringKey` connect `AppStringKey` to `Sendable`, `AppStrings`, `.text`, `BootstrapStage`, `AppLanguage`?**
  _High betweenness centrality (0.111) - this node is a cross-community bridge._
- **Are the 40 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 40 INFERRED edges - model-reasoned connections that need verification._
- **What connects `overview`, `workspace`, `account` to the rest of the system?**
  _704 weakly-connected nodes found - possible missing edges._
- **Should `ComfyColab_App/scripts/local_connect.py` be split into smaller, more focused modules?**
  _Cohesion score 0.09672830725462304 - nodes in this community are weakly interconnected._
- **Why does `String` connect `String` to `MockPTYHandle`, `AppUpdateService`, `.text`, `ColabOrchestrator`, `DashboardView`, `AppLanguage`, `AuthPromptSheet`, `WebViewNavigationHelper`, `Coordinator`, `View`, `ColabSessionRecord`, `ColabAuthService`, `FLXButton`, `AppReleaseInfo`, `LogConsoleView`, `.raceTunnelReadinessOrExit`, `FLXTextEditor`, `PTYSessionState`, `CodingKeys`, `.webView`, `FLXButtonStyleBody`, `FLXTextField`, `AppUpdateError`, `AppUpdateState`, `SSHCommandBuilder`, `Sendable`, `.navigationDecision`, `AppStrings`, `AppSettings`, `ModelDownloaderSheet`, `View`, `CodingKeys`, `AppController`, `AppLanguage`, `.establishTunnelAndBootstrap`, `FLXSecureField`, `MockAuthService`, `Equatable`?**
  _High betweenness centrality (0.106) - this node is a cross-community bridge._
- **Should `subprocess` be split into smaller, more focused modules?**
  _Cohesion score 0.11088709677419355 - nodes in this community are weakly interconnected._
- **Why does `SwiftUI` connect `SwiftUI` to `AnyFLXBadgeStyle`, `FLXEmptyStyle.swift`, `View`, `FLXProgressViewVariant`, `AnyFLXCollapsibleStyle`, `FLXFormFieldStyle.swift`, `FLXRadiusScale`, `AnyFLXFieldLabelStyle`, `LogConsoleView`, `FLXSkeletonStyle.swift`, `FLXTypography`, `FLXTextEditor`, `FLXTheme`, `View`, `FLXAvatarSize`, `FLXTextField`, `FLXButtonStyleBody`, `.activeSessionsCard`, `FLXCardStyle.swift`, `View`, `FLXCard`, `FLXSecureField`?**
  _High betweenness centrality (0.097) - this node is a cross-community bridge._