# Graph Report - ComfyColab  (2026-12-08)

## Corpus Check
- 140 files · ~146,812 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 3637 nodes · 7825 edges · 372 communities (92 shown, 280 thin omitted)
- Extraction: 88% EXTRACTED · 12% INFERRED · 0% AMBIGUOUS · INFERRED: 922 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `6a00b10b`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- ComfyColab_App/scripts/local_connect.py
- InMemoryTailscaleAuthKeyStore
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
- os
- DashboardView
- ColabOrchestrator
- AppLanguage
- FLXButton
- FLXEmptyStyle.swift
- AuthPromptSheet
- PTYProcessError
- NotifyingIdleWatchdogAdapter
- markdown_sections.py
- Coordinator
- AppDelegate
- View
- ColabSessionRecord
- comfyColab_Notebook/tests/test_comfycolab.py
- FLXFormFieldStyle.swift
- .stripANSI
- FLXButton
- shutil
- PTYSessionState
- ComfyColab_App/comfycolab/downloader.py
- IdleWatchdog
- MockPTYHandle
- FLXAvatarSize
- install_custom_nodes_requirements
- SSHCommandBuilder
- TestHeadlessAndPreMountDrive
- AppState
- FLXFieldLabelOrientation
- TelemetrySnapshot
- TelemetryTaskHolder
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
- .establishTunnelAndBootstrap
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
- FLXCardDescription
- AnyFLXItemDescriptionStyle
- Equatable
- FLXProgressViewVariant
- AnyFLXItemSeparatorStyle
- AnyFLXCollapsibleStyle
- FLXRadiusScale
- AnyFLXFieldLabelStyle
- LogConsoleView
- FLXSkeletonStyle.swift
- FLXTypography
- .raceTunnelReadinessOrExit
- FLXTextEditor
- SwiftUI
- CodingKeys
- FLXTheme
- Foundation
- FLXDefaultItemStyleBody
- View
- FLXButtonStyleBody
- AnyView
- Configuration
- AnyFLXItemStyle
- String
- AnyFLXItemTitleStyle
- WebViewNavigationDecision
- AppStrings
- CoreGraphics
- MockTelemetryHTTPFetcher
- ModelsAndStateTests
- EnvironmentValues
- FLXOpacity
- PTYSignal

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 313 edges
2. `ColabOrchestrator` - 148 edges
3. `DashboardView` - 46 edges
4. `MockTunnelFactory` - 46 edges
5. `AppLanguage` - 43 edges
6. `AppController` - 41 edges
7. `ColabOrchestratorTests` - 38 edges
8. `FLXButton` - 38 edges
9. `TelemetrySnapshot` - 38 edges
10. `FLXComfyCardStyle` - 36 edges

## Surprising Connections (you probably didn't know these)
- `testSemanticVersionParsingAndComparison()` --calls--> `SemanticVersion`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Tests/ComfyColabCoreTests/AppUpdateServiceTests.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabCore/Services/AppUpdateService.swift
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.report` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/AccountSetupView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.detailSurface` --calls--> `ComfyWebView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyWebView.swift
- `.body` --calls--> `ComfyReelPopoutView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/ComfyWebView.swift

## Import Cycles
- None detected.

## Communities (372 total, 280 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.09
Nodes (12): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting, KeychainColabAccountVault (+4 more)

### Community 1 - "ComfyColab_App/scripts/local_connect.py"
Cohesion: 0.10
Nodes (16): build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key(), _sync_remote_outputs_loop() (+8 more)

### Community 2 - "InMemoryTailscaleAuthKeyStore"
Cohesion: 0.12
Nodes (6): InMemoryTailscaleAuthKeyStore, KeychainTailscaleAuthKeyStore, TailscaleSecretStoreError, .errorDescription, keychainFailure, Security

### Community 4 - "ComfyColab_App/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (24): get_colab_secret(), build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys() (+16 more)

### Community 5 - "AppStringKey"
Cohesion: 0.01
Nodes (307): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+299 more)

### Community 6 - "steps"
Cohesion: 0.10
Nodes (20): jobs, verify-python, python-version, version-dir, name, on, pull_request, push (+12 more)

### Community 8 - "shutil"
Cohesion: 0.04
Nodes (46): load_model_subfolders(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), _get_git_head(), _get_git_remote_url(), _get_preferred_backup_path(), install_comfyreel_if_enabled() (+38 more)

### Community 10 - "PreFlightService"
Cohesion: 0.08
Nodes (15): AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL (+7 more)

### Community 11 - ".text"
Cohesion: 0.10
Nodes (16): FLXAvatar, FLXItemGroup, .body, AccountSetupView, .authDetailBody, .authTintColor, .body, .googleAccountCard (+8 more)

### Community 15 - "String"
Cohesion: 0.11
Nodes (5): MockAccountVault, .activeSessionMarker, .deleteCalls, .restoreCalls, .saveCalls

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (20): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+12 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "ColabOrchestrator"
Cohesion: 0.20
Nodes (14): ColabOrchestratorTests, LockedRecorder, .events, .sentInputs, .spawnedCommands, MockBrowserOpener, .openedURLs, MockCommandRunner (+6 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "ComfyColab_App/comfycolab/sync_daemon.py"
Cohesion: 0.09
Nodes (16): create_compact_nodes_backup(), _iter_backup_files(), _is_pid_alive(), _read_pid_file(), run_sync_daemons(), _server_alive(), _sync_worker(), start_custom_nodes_backup_daemon() (+8 more)

### Community 21 - "os"
Cohesion: 0.05
Nodes (32): build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), _launch_detached_server(), run_comfyui() (+24 more)

### Community 23 - "DashboardView"
Cohesion: 0.06
Nodes (23): MenuBarStatusLabel, .body, .compactLabel, .iconName, LiquidGlassFormatters, DashboardView, .activeReconnectAttempt, .body (+15 more)

### Community 24 - "ColabOrchestrator"
Cohesion: 0.09
Nodes (12): BrowserOpening, ColabOrchestrator, .canForceStopRemoteRuntime, .preferredWorkspaceURL, IdleWatchdogMonitoring, LocalHealthProbing, TelemetryMonitoring, URLSessionHealthProbe (+4 more)

### Community 26 - "AppLanguage"
Cohesion: 0.08
Nodes (22): DashboardSection, account, .id, logs, overview, .symbolName, workspace, .emailInitials (+14 more)

### Community 29 - "FLXButton"
Cohesion: 0.14
Nodes (11): FLXButton, .heroPrimaryActionColumn, .toolbarPrimaryActions, .actionsSection, PhoneVCamQRSheet, .footerActions, .headerRow, .isSecureHTTPS (+3 more)

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 32 - "AuthPromptSheet"
Cohesion: 0.09
Nodes (18): AuthPromptPresentation, colabOAuth, driveMount, .id, AuthPromptSheet, .authURL, .codePlaceholder, .footerActionsView (+10 more)

### Community 34 - "PTYProcessError"
Cohesion: 0.13
Nodes (9): PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed, invalidUTF8Input, pipeCreationFailed, writeFailed (+1 more)

### Community 36 - "markdown_sections.py"
Cohesion: 0.14
Nodes (8): _anchor(), _link_labels(), _main(), replace_section(), SectionCandidate, SectionDiagnostic, SectionReplacementError, validate_section_selector()

### Community 37 - "Coordinator"
Cohesion: 0.08
Nodes (3): ComfyHostingWKWebView, .acceptsFirstResponder, Coordinator

### Community 41 - "View"
Cohesion: 0.09
Nodes (20): Color, AppState, .accentColor, .macroStageIndex, .symbolName, BrandAvatarIconView, .body, FLXComfyCardStyleBody (+12 more)

### Community 43 - "ColabSessionRecord"
Cohesion: 0.16
Nodes (9): ColabSessionRecord, .name, ColabSessionDiscovery, SessionDiscovering, AsyncSessionDiscovery, CountingSessionDiscovery, .discoverCallCount, InMemorySavedAccountStore (+1 more)

### Community 45 - "FLXFormFieldStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXFormFieldDescriptionStyle, AnyFLXFormFieldErrorStyle, AnyFLXFormFieldStyle, EnvironmentValues, .flxFormFieldDescriptionStyle (+23 more)

### Community 46 - ".stripANSI"
Cohesion: 0.06
Nodes (26): ColabAuthError, .errorDescription, signOutFailed, ColabAuthService, ColabAuthServicing, ColabAuthStatus, checking, .email (+18 more)

### Community 47 - "FLXButton"
Cohesion: 0.08
Nodes (16): ComfyWebView, .activeViewModel, .body, .comfyPaneActive, .comfyReelURL, .effectiveRootURL, .glassToolbar, .isTailscaleRouteActive (+8 more)

### Community 50 - "shutil"
Cohesion: 0.06
Nodes (25): create_compact_nodes_backup(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url(), _get_preferred_backup_path(), install_or_update_node() (+17 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.14
Nodes (3): DarwinPTYHandle, .processIdentifier, PTYSessionState

### Community 58 - "ComfyColab_App/comfycolab/downloader.py"
Cohesion: 0.08
Nodes (16): main(), run_doctor(), run_download(), run_serve_headless(), run_sync_daemons_cmd(), download_model_file(), load_or_save_tokens(), normalize_folder_name() (+8 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.15
Nodes (5): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop

### Community 62 - "FLXAvatarSize"
Cohesion: 0.06
Nodes (31): .body, FLXAvatarBadge, .body, FLXAvatarGroup, .body, FLXAvatarGroupCount, .body, FLXAvatarGroupCountBody (+23 more)

### Community 64 - "install_custom_nodes_requirements"
Cohesion: 0.25
Nodes (4): _compute_requirements_stamp(), filter_safe_requirements(), install_custom_nodes_requirements(), _compute_requirements_stamp()

### Community 67 - "AppState"
Cohesion: 0.12
Nodes (13): AppState, bootstrapping, error, .hasRemoteRuntime, idle, .isActiveSession, preFlight, provisioning (+5 more)

### Community 68 - "FLXFieldLabelOrientation"
Cohesion: 0.25
Nodes (3): FLXFieldLabelOrientation, horizontal, vertical

### Community 69 - "TelemetrySnapshot"
Cohesion: 0.07
Nodes (28): DiscoverySource, cli, sessionsJson, DownloadMode, batch, single, ModelDownloadError, cancelled (+20 more)

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "AppSettings"
Cohesion: 0.09
Nodes (17): .languageSwitchPill, SettingsView, .body, .isDrivePathValid, .isFormValid, .isIdleMinutesValid, .isPortValid, .isSessionNameValid (+9 more)

### Community 76 - "TelemetryService"
Cohesion: 0.26
Nodes (4): TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryService, URLSessionTelemetryFetcher

### Community 77 - "GPUType"
Cohesion: 0.19
Nodes (9): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+1 more)

### Community 78 - ".activeSessionsCard"
Cohesion: 0.09
Nodes (21): FLXCardFooter, .body, FLXEmpty, FLXEmptyContent, .body, FLXEmptyDescription, FLXEmptyHeader, .body (+13 more)

### Community 79 - "FLXCardStyle.swift"
Cohesion: 0.08
Nodes (30): .body, .body, .body, AnyFLXCardDescriptionStyle, AnyFLXCardStyle, AnyFLXCardTitleStyle, EnvironmentValues, .flxCardDescriptionStyle (+22 more)

### Community 80 - "ModelDownloaderSheet"
Cohesion: 0.12
Nodes (14): ModelDownloaderSheet, .accentColor, .batchEntryCount, .currentRequest, .headerView, .isFilenameValid, .isFolderValid, .isFormValid (+6 more)

### Community 83 - "AppError"
Cohesion: 0.14
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 84 - "View"
Cohesion: 0.07
Nodes (25): FLXItem, FLXItemActions, .body, FLXItemContent, .body, FLXItemDescription, FLXItemFooter, .body (+17 more)

### Community 91 - "CodingKeys"
Cohesion: 0.12
Nodes (17): CodingKeys, autoCheckForUpdates, driveDataPath, enableOutputToInputSync, enableTailscaleHybrid, extraArgs, idleStopMinutes, installComfyReel (+9 more)

### Community 92 - "AppController"
Cohesion: 0.10
Nodes (10): AppController, ComfyColabApp, .body, FLXAvatarFallback, .body, .sidebarFooter, MenuBarView, .body (+2 more)

### Community 93 - "FLXCard"
Cohesion: 0.09
Nodes (41): FLXBadge, FLXCard, FLXCardContent, .body, FLXCardHeader, .body, FLXCardTitle, FLXFieldLabel (+33 more)

### Community 94 - "AppLanguage"
Cohesion: 0.12
Nodes (14): UpdateSheet, .availableReleaseForAction, .currentVersion, .footerView, .isBusyTransfer, .isUpdateInstallBlocked, .language, .stateContentCard (+6 more)

### Community 95 - "TelemetryServiceError"
Cohesion: 0.18
Nodes (4): TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload

### Community 98 - "FLXSecureField"
Cohesion: 0.06
Nodes (22): FLXSecureField, .body, .borderColor, .borderWidth, FLXSecureFieldMetrics, FLXSecureTextFieldGroup, .body, .body (+14 more)

### Community 99 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 100 - ".findAvailablePort"
Cohesion: 0.22
Nodes (3): PortProbing, SocketPortProbe, MockPortProbe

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
Cohesion: 0.22
Nodes (3): PTYProcessRunner, LockedCollector, .text

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

### Community 120 - "BootstrapStage"
Cohesion: 0.12
Nodes (14): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+6 more)

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.08
Nodes (20): .body, FLXBadgeVariant, destructive, outline, primary, secondary, AnyFLXBadgeStyle, EnvironmentValues (+12 more)

### Community 133 - "os"
Cohesion: 0.04
Nodes (37): main(), run_doctor(), load_model_subfolders(), install_custom_nodes_requirements(), download_model_file(), load_or_save_tokens(), normalize_folder_name(), process_batch_text() (+29 more)

### Community 135 - "AnyFLXItemDescriptionStyle"
Cohesion: 0.33
Nodes (4): .body, AnyFLXItemDescriptionStyle, FLXDefaultItemDescriptionStyle, FLXItemDescriptionStyle

### Community 136 - "Equatable"
Cohesion: 0.05
Nodes (29): AppReleaseInfo, AppUpdateError, checksumMismatch, installFailed, invalidBundle, invalidResponse, network, noCompatibleAsset (+21 more)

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

### Community 304 - "AnyFLXFieldLabelStyle"
Cohesion: 0.16
Nodes (10): .body, AnyFLXFieldLabelStyle, EnvironmentValues, .flxFieldLabelStyleOverride, FLXFieldLabelStyle, FLXFieldLabelStyleBody, .body, .labelText (+2 more)

### Community 305 - "LogConsoleView"
Cohesion: 0.18
Nodes (9): FLXTextFieldGroup, FLXTextFieldGroupAddon, .body, LogConsoleView, .body, .filteredEntries, .language, .logBodyContainer (+1 more)

### Community 306 - "FLXSkeletonStyle.swift"
Cohesion: 0.11
Nodes (14): FLXSkeleton, .body, AnyFLXSkeletonStyle, EnvironmentValues, .flxSkeletonStyle, FLXDefaultSkeletonStyle, FLXDefaultSkeletonStyleBody, .body (+6 more)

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
Cohesion: 0.17
Nodes (8): AppKit, Combine, ComfyColabCore, CoreImage, CoreImage.CIFilterBuiltins, SwiftUI, UserNotifications, WebKit

### Community 312 - "CodingKeys"
Cohesion: 0.12
Nodes (15): GitHubReleasePayload, Asset, CodingKeys, browserDownloadURL, name, size, CodingKeys, assets (+7 more)

### Community 313 - "FLXTheme"
Cohesion: 0.19
Nodes (6): FLXTheme, EnvironmentValues, .flxTheme, FLXThemeKey, View, FLXColorTokens

### Community 314 - "Foundation"
Cohesion: 0.23
Nodes (6): testSemanticVersionParsingAndComparison(), MockFetcherError, connectionRefused, CryptoKit, Foundation, XCTest

### Community 316 - "FLXDefaultItemStyleBody"
Cohesion: 0.13
Nodes (13): FLXDefaultItemMediaStyleBody, .body, .mediaDiameter, FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding (+5 more)

### Community 317 - "View"
Cohesion: 0.17
Nodes (10): FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyleBody, .body, FLXDefaultItemTitleStyleBody, .body, FLXItemDescriptionStyleConfiguration, FLXItemSeparatorStyleConfiguration (+2 more)

### Community 318 - "FLXButtonStyleBody"
Cohesion: 0.06
Nodes (23): .body, FLXButtonVariant, ghost, link, outline, primary, secondary, AnyFLXButtonStyle (+15 more)

### Community 322 - "Configuration"
Cohesion: 0.27
Nodes (4): .body, AnyFLXItemMediaStyle, FLXDefaultItemMediaStyle, FLXItemMediaStyle

### Community 323 - "AnyFLXItemStyle"
Cohesion: 0.26
Nodes (8): FLXCardDescriptionStyleKey, .body, AnyFLXItemStyle, FLXDefaultItemStyle, FLXItemDescriptionStyleKey, FLXItemMediaStyleKey, FLXItemStyle, FLXItemStyleKey

### Community 324 - "String"
Cohesion: 0.12
Nodes (6): GPUType, .vramSpecBadge, String, .activeURL, WebViewNavigationHelper, WebViewPolicyTests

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
Cohesion: 0.18
Nodes (3): MockTelemetryHTTPFetcher, .requestedURLs, TelemetryAndWatchdogTests

### Community 334 - "EnvironmentValues"
Cohesion: 0.33
Nodes (6): EnvironmentValues, .flxItemDescriptionStyle, .flxItemMediaStyle, .flxItemSeparatorStyle, .flxItemStyle, .flxItemTitleStyle

### Community 359 - "PTYSignal"
Cohesion: 0.16
Nodes (11): ParsePhase, bootstrapping, driveMount, provisioning, PTYSignal, bootstrapStage, colabAuthRequired, driveAuthPropagated (+3 more)

## Knowledge Gaps
- **746 isolated node(s):** `WebKit`, `downloading`, `saved`, `failed`, `.zoomPercentageText` (+741 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 1633 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **280 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AppStringKey` connect `AppStringKey` to `AppStrings`, `ColabSessionRecord`, `BootstrapStage`, `AppLanguage`, `FLXCard`?**
  _High betweenness centrality (0.163) - this node is a cross-community bridge._
- **Are the 41 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 41 INFERRED edges - model-reasoned connections that need verification._
- **What connects `WebKit`, `downloading`, `saved` to the rest of the system?**
  _746 weakly-connected nodes found - possible missing edges._
- **Should `SavedColabAccount` be split into smaller, more focused modules?**
  _Cohesion score 0.09158249158249158 - nodes in this community are weakly interconnected._
- **Why does `String` connect `String` to `InMemoryTailscaleAuthKeyStore`, `MockPTYHandle`, `Equatable`, `.text`, `PTYOutputParser`, `String`, `ColabOrchestrator`, `DashboardView`, `ColabOrchestrator`, `AppLanguage`, `AuthPromptSheet`, `PTYProcessError`, `Coordinator`, `View`, `ColabSessionRecord`, `.stripANSI`, `FLXButton`, `LogConsoleView`, `.raceTunnelReadinessOrExit`, `FLXTextEditor`, `CodingKeys`, `MockPTYHandle`, `FLXButtonStyleBody`, `SSHCommandBuilder`, `AppStrings`, `AppSettings`, `.activeSessionsCard`, `ModelDownloaderSheet`, `View`, `CodingKeys`, `AppController`, `FLXCard`, `AppLanguage`, `.establishTunnelAndBootstrap`, `FLXSecureField`, `MockAuthService`, `PTYSignal`, `LockedCollector`?**
  _High betweenness centrality (0.158) - this node is a cross-community bridge._
- **Should `ComfyColab_App/scripts/local_connect.py` be split into smaller, more focused modules?**
  _Cohesion score 0.1021021021021021 - nodes in this community are weakly interconnected._
- **Why does `SwiftUI` connect `SwiftUI` to `AnyFLXBadgeStyle`, `FLXEmptyStyle.swift`, `View`, `FLXProgressViewVariant`, `AnyFLXCollapsibleStyle`, `FLXFormFieldStyle.swift`, `FLXRadiusScale`, `AnyFLXFieldLabelStyle`, `LogConsoleView`, `FLXSkeletonStyle.swift`, `FLXTypography`, `FLXTextEditor`, `FLXTheme`, `FLXAvatarSize`, `FLXButtonStyleBody`, `AnyFLXItemStyle`, `FLXFieldLabelOrientation`, `.activeSessionsCard`, `FLXCardStyle.swift`, `View`, `FLXCard`, `FLXSecureField`?**
  _High betweenness centrality (0.105) - this node is a cross-community bridge._