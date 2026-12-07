# Graph Report - ComfyColab  (2026-12-07)

## Corpus Check
- 135 files · ~133,378 words
- Verdict: corpus is large enough that graph structure adds value.
- Unclassified: 10 file(s) not represented in the graph (top: (none) 4, .ipynb 4, .entitlements 1)

## Summary
- 3334 nodes · 7093 edges · 359 communities (91 shown, 268 thin omitted)
- Extraction: 89% EXTRACTED · 11% INFERRED · 0% AMBIGUOUS · INFERRED: 815 edges (avg confidence: 0.84)
- Token cost: 0 input · 0 output

## Graph Freshness
- Built from commit: `7ac99697`
- Run `git rev-parse HEAD` and compare to check if the graph is stale.
- Run `graphify update .` after code changes (no API cost).

## Community Hubs (Navigation)
- SavedColabAccount
- ComfyColab_App/scripts/local_connect.py
- comfyColab_Notebook/comfycolab/__init__.py
- ComfyColab_App/tests/test_comfycolab.py
- ComfyColab_App/comfycolab/ssh_tunnel.py
- AppStringKey
- steps
- subprocess
- PreFlightService
- AppController
- PTYOutputParser
- ComfyColab_App/comfycolab/__init__.py
- comfyColab_Notebook/comfycolab/ssh_tunnel.py
- common.sh
- MockTunnelFactory
- steps
- ComfyColab_App/comfycolab/sync_daemon.py
- DashboardView
- ColabOrchestrator
- AppLanguage
- XCTestCase
- FLXEmptyStyle.swift
- Coordinator
- markdown_sections.py
- Equatable
- AppSettings
- AppDelegate
- View
- comfyColab_Notebook/tests/test_comfycolab.py
- FLXFormFieldStyle.swift
- .stripANSI
- shutil
- PTYSessionState
- ModelDownloaderSheet
- IdleWatchdog
- json
- AuthPromptSheet
- .telemetryStripBody
- SSHCommandBuilder
- ComfyColab_App/comfycolab/tunnel.py
- AppState
- .buildTunnelArguments
- ModelDownloadRequest
- TelemetrySnapshot
- base
- SettingsView
- Package.swift
- GPUType
- ComfyWebView
- FLXCardStyle.swift
- TelemetryService
- AppError
- View
- CodingKeys
- NotifyingIdleWatchdogAdapter
- .text
- String
- TelemetryServiceError
- ColabSessionRecord
- FLXSecureField
- targets
- ModelDownloadError
- project.yml
- ComfyColab
- TestSSHTailscaleAndLocalConnect
- TestSSHTailscaleAndLocalConnect
- ComfyColabCore
- TelemetryTaskHolder
- TestRequirementFiltersPixaromaAndBackup
- TestRequirementFiltersPixaromaAndBackup
- ComfyColabCoreTests
- TestConfigAndNotebooks
- TestDownloaderAndCuda
- TestStorageAndSymlinks
- TestConfigAndNotebooks
- TestStorageAndSymlinks
- AppStrings
- remote_bootstrap.sh
- TestDownloaderAndCuda
- build_dmg.sh
- build_app.sh
- comfycolab
- comfycolab
- AnyFLXBadgeStyle
- FLXProgressViewVariant
- .refreshPreFlight
- AnyFLXCollapsibleStyle
- FLXRadiusScale
- comfyColab_Notebook/comfycolab/tunnel.py
- AnyFLXFieldLabelStyle
- .savedAccountsCard
- FLXSkeletonStyle.swift
- FLXTypography
- .raceTunnelReadinessOrExit
- FLXTextEditor
- SwiftUI
- AnyFLXAvatarStyle
- FLXAvatarSize
- AnyFLXToggleStyle
- Foundation
- FLXAvatar.swift
- FLXItemStyle.swift
- View
- FLXButtonStyleBody
- FLXTextField
- AnyFLXButtonStyle
- AnyView
- Configuration
- AnyFLXItemStyle
- AnyFLXItemDescriptionStyle
- Codable
- AnyFLXItemTitleStyle
- FLXButtonVariant
- MockTelemetryHTTPFetcher
- get_colab_secret
- FLXCardDescription
- FLXDefaultItemMediaStyleBody
- FLXDefaultAvatarStyleBody
- .horizontalPadding
- EnvironmentValues
- FLXToggleStyleBody
- FLXOpacity

## God Nodes (most connected - your core abstractions)
1. `AppStringKey` - 253 edges
2. `ColabOrchestrator` - 138 edges
3. `DashboardView` - 45 edges
4. `MockTunnelFactory` - 44 edges
5. `AppController` - 38 edges
6. `TelemetrySnapshot` - 38 edges
7. `ColabOrchestratorTests` - 36 edges
8. `PTYOutputParser` - 33 edges
9. `FLXButton` - 32 edges
10. `ModelDownloaderSheet` - 32 edges

## Surprising Connections (you probably didn't know these)
- `.body` --calls--> `LiquidGlassCanvasBackdrop`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Theme/LiquidGlassTheme.swift
- `.report` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/AccountSetupView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.metricsCard` --references--> `AppController`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/MenuBarView.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift
- `.body` --calls--> `DashboardView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/DashboardView.swift
- `.body` --calls--> `SettingsView`  [INFERRED]
  ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/App/ComfyColabApp.swift → ComfyColab_App/macos/ComfyColab/Sources/ComfyColabApp/Views/SettingsView.swift

## Import Cycles
- None detected.

## Communities (359 total, 268 thin omitted)

### Community 0 - "SavedColabAccount"
Cohesion: 0.09
Nodes (12): ColabAccountVaultError, .errorDescription, keychainOperationFailed, missingActiveToken, missingSavedToken, sessionFileError, ColabAccountVaulting, KeychainColabAccountVault (+4 more)

### Community 1 - "ComfyColab_App/scripts/local_connect.py"
Cohesion: 0.10
Nodes (16): build_ssh_forward_command(), discover_endpoint_paths(), format_ssh_config_block(), _is_local_port_open(), load_endpoint_config(), main(), prepare_private_key(), _sync_remote_outputs_loop() (+8 more)

### Community 2 - "comfyColab_Notebook/comfycolab/__init__.py"
Cohesion: 0.05
Nodes (29): main(), run_doctor(), create_compact_nodes_backup(), clone_or_update_comfyui(), enable_tcmalloc(), ensure_transformers_compatibility(), filter_torch_requirements(), find_tcmalloc_path() (+21 more)

### Community 4 - "ComfyColab_App/comfycolab/ssh_tunnel.py"
Cohesion: 0.10
Nodes (18): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+10 more)

### Community 5 - "AppStringKey"
Cohesion: 0.01
Nodes (247): AppStringKey, accountActiveBadge, accountAddAnotherButton, accountCancelSignInButton, accountCheckingBadge, accountEmailLabel, accountExpiryLabel, accountNotSignedInHint (+239 more)

### Community 6 - "steps"
Cohesion: 0.10
Nodes (20): jobs, verify-python, python-version, version-dir, name, on, pull_request, push (+12 more)

### Community 8 - "subprocess"
Cohesion: 0.05
Nodes (37): create_compact_nodes_backup(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head(), filter_safe_requirements(), _get_git_head(), _get_git_remote_url(), install_custom_nodes_requirements() (+29 more)

### Community 10 - "PreFlightService"
Cohesion: 0.08
Nodes (15): AsyncPipeReader, PreFlightCommandResult, PreFlightReport, .isReady, PreFlightService, .defaultSettingsURL, .privateKeyURL, .publicKeyURL (+7 more)

### Community 11 - "AppController"
Cohesion: 0.07
Nodes (16): AppController, ComfyColabApp, .body, AccountSetupView, .authTintColor, .body, .isBusyWithRuntime, .language (+8 more)

### Community 14 - "PTYOutputParser"
Cohesion: 0.10
Nodes (12): ParsePhase, bootstrapping, driveMount, provisioning, PTYOutputParser, PTYSignal, bootstrapStage, colabAuthRequired (+4 more)

### Community 15 - "ComfyColab_App/comfycolab/__init__.py"
Cohesion: 0.08
Nodes (18): download_model_file(), normalize_folder_name(), process_batch_text(), redact_url_tokens(), _resolve_remote_filename(), scan_model_folders(), run_downloader_ui(), on_button_click() (+10 more)

### Community 16 - "comfyColab_Notebook/comfycolab/ssh_tunnel.py"
Cohesion: 0.09
Nodes (21): build_sshd_config(), build_tailscale_serve_command(), build_tailscale_up_command(), build_tailscaled_command(), configure_tailscale_serve(), ensure_openssh_server(), ensure_persistent_host_keys(), ensure_tailscale_installed() (+13 more)

### Community 17 - "common.sh"
Cohesion: 0.11
Nodes (30): check-prerequisites.sh script, check_dir(), check_file(), find_specify_root(), format_speckit_command(), get_current_branch(), get_feature_paths(), get_invoke_separator() (+22 more)

### Community 18 - "MockTunnelFactory"
Cohesion: 0.05
Nodes (29): AsyncSessionDiscovery, ColabOrchestratorTests, CountingSessionDiscovery, .discoverCallCount, InlineIdleWatchdog, InlineTelemetryMonitor, InMemorySavedAccountStore, LockedRecorder (+21 more)

### Community 19 - "steps"
Cohesion: 0.05
Nodes (37): args, inputs, integration, spec, speckit_review_plan_verdict, speckit_review_spec_verdict, default, prompt (+29 more)

### Community 20 - "ComfyColab_App/comfycolab/sync_daemon.py"
Cohesion: 0.13
Nodes (13): _get_preferred_backup_path(), _is_pid_alive(), _read_pid_file(), run_sync_daemons(), _server_alive(), start_custom_nodes_backup_daemon(), _sync_worker(), start_detached_sync_daemons() (+5 more)

### Community 23 - "DashboardView"
Cohesion: 0.08
Nodes (21): DashboardSection, account, .id, logs, overview, .symbolName, workspace, DashboardView (+13 more)

### Community 24 - "ColabOrchestrator"
Cohesion: 0.12
Nodes (4): ColabOrchestrator, .canForceStopRemoteRuntime, IdleWatchdogMonitoring, TelemetryMonitoring

### Community 26 - "AppLanguage"
Cohesion: 0.15
Nodes (11): DownloadBannerState, downloading, failed, saved, AppLanguage, .displayName, en, vi (+3 more)

### Community 31 - "FLXEmptyStyle.swift"
Cohesion: 0.05
Nodes (45): .body, .body, .body, .body, AnyFLXEmptyDescriptionStyle, AnyFLXEmptyMediaStyle, AnyFLXEmptyStyle, AnyFLXEmptyTitleStyle (+37 more)

### Community 34 - "Coordinator"
Cohesion: 0.06
Nodes (11): ComfyHostingWKWebView, .acceptsFirstResponder, ComfyWKWebViewRepresentable, Coordinator, WebViewNavigationDecision, allow, cancel, download (+3 more)

### Community 36 - "markdown_sections.py"
Cohesion: 0.14
Nodes (8): _anchor(), _link_labels(), _main(), replace_section(), SectionCandidate, SectionDiagnostic, SectionReplacementError, validate_section_selector()

### Community 37 - "Equatable"
Cohesion: 0.17
Nodes (11): BootstrapStage, COMFY_CORE, CUSTOM_NODES, DRIVE_CHECK, LAUNCHING, PATCHES, .progress, READY (+3 more)

### Community 38 - "AppSettings"
Cohesion: 0.29
Nodes (4): .isDrivePathValid, .isSessionNameValid, AppSettings, .localPortProbeRange

### Community 41 - "View"
Cohesion: 0.12
Nodes (15): Color, BrandAvatarIconView, .body, FLXComfyCardStyleBody, .body, LiquidGlassCanvasBackdrop, .body, LiquidGlassChromeModifier (+7 more)

### Community 45 - "FLXFormFieldStyle.swift"
Cohesion: 0.07
Nodes (31): .body, .body, .body, AnyFLXFormFieldDescriptionStyle, AnyFLXFormFieldErrorStyle, AnyFLXFormFieldStyle, EnvironmentValues, .flxFormFieldDescriptionStyle (+23 more)

### Community 46 - ".stripANSI"
Cohesion: 0.08
Nodes (18): ColabAuthService, ColabAuthStatus, checking, .email, error, .isSignedIn, signedIn, signedOut (+10 more)

### Community 50 - "shutil"
Cohesion: 0.06
Nodes (30): _compute_requirements_stamp(), _flatten_directory_safely(), migrate_and_flatten_storage(), load_model_subfolders(), _compute_requirements_stamp(), ensure_pixaroma_latest(), export_custom_nodes_manifest(), _fetch_default_head() (+22 more)

### Community 54 - "PTYSessionState"
Cohesion: 0.07
Nodes (16): DarwinPTYHandle, .processIdentifier, PTYHandleProtocol, PTYProcessError, .errorDescription, executableNotFound, forkPTYFailed, inputStreamClosed (+8 more)

### Community 58 - "ModelDownloaderSheet"
Cohesion: 0.12
Nodes (14): ModelDownloaderSheet, .accentColor, .batchEntryCount, .currentRequest, .headerView, .isFilenameValid, .isFolderValid, .isFormValid (+6 more)

### Community 60 - "IdleWatchdog"
Cohesion: 0.17
Nodes (6): IdleWatchdog, WatchdogAction, none, sendPreStopWarning, triggerAutoStop, TelemetryAndWatchdogTests

### Community 61 - "json"
Cohesion: 0.09
Nodes (14): main(), run_doctor(), run_download(), run_serve_headless(), run_sync_daemons_cmd(), load_model_subfolders(), load_or_save_tokens(), find_tcmalloc_path() (+6 more)

### Community 62 - "AuthPromptSheet"
Cohesion: 0.09
Nodes (18): AuthPromptPresentation, colabOAuth, driveMount, .id, AuthPromptSheet, .authURL, .codePlaceholder, .footerActionsView (+10 more)

### Community 64 - ".telemetryStripBody"
Cohesion: 0.11
Nodes (9): MenuBarStatusLabel, .body, .compactLabel, .iconName, FLXSkeleton, LiquidGlassFormatters, .authDetailBody, .computeUnitsTile (+1 more)

### Community 66 - "ComfyColab_App/comfycolab/tunnel.py"
Cohesion: 0.06
Nodes (17): launch_headless(), build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), _launch_detached_server() (+9 more)

### Community 67 - "AppState"
Cohesion: 0.11
Nodes (16): AppState, bootstrapping, error, .hasRemoteRuntime, idle, .isActiveSession, preFlight, provisioning (+8 more)

### Community 71 - "TelemetrySnapshot"
Cohesion: 0.13
Nodes (12): TelemetrySnapshot, .hasActiveQueueWork, .ramUsageRatio, .vramUsageRatio, .ramTotalGB, .ramTotalMB, .ramUsedGB, .ramUsedMB (+4 more)

### Community 72 - "base"
Cohesion: 0.11
Nodes (19): ASSETCATALOG_COMPILER_APPICON_NAME, ASSETCATALOG_COMPILER_GLOBAL_ACCENT_COLOR_NAME, CODE_SIGN_ENTITLEMENTS, CODE_SIGN_IDENTITY, CODE_SIGN_STYLE, CURRENT_PROJECT_VERSION, DEFINES_MODULE, ENABLE_HARDENED_RUNTIME (+11 more)

### Community 73 - "SettingsView"
Cohesion: 0.11
Nodes (9): .languageSwitchPill, SettingsView, .body, .isFormValid, .isIdleMinutesValid, .isPortValid, .language, .parsedIdleMinutes (+1 more)

### Community 77 - "GPUType"
Cohesion: 0.18
Nodes (9): GPUConfig, GPUType, a100, .displayName, g4, h100, .id, l4 (+1 more)

### Community 78 - "ComfyWebView"
Cohesion: 0.12
Nodes (7): ComfyWebView, .body, .endpointPill, .glassToolbar, .webSurface, ComfyWebViewModel, .zoomPercentageText

### Community 79 - "FLXCardStyle.swift"
Cohesion: 0.08
Nodes (30): .body, .body, AnyFLXCardDescriptionStyle, AnyFLXCardStyle, AnyFLXCardTitleStyle, EnvironmentValues, .flxCardDescriptionStyle, .flxCardStyle (+22 more)

### Community 80 - "TelemetryService"
Cohesion: 0.26
Nodes (4): TelemetryHTTPFetching, TelemetryHTTPResponse, TelemetryService, URLSessionTelemetryFetcher

### Community 83 - "AppError"
Cohesion: 0.14
Nodes (12): AppError, bootstrapFailed, cliMissing, colabAuthFailed, driveMountTimeout, .errorDescription, freeTierRestricted, gpuUnavailable (+4 more)

### Community 84 - "View"
Cohesion: 0.05
Nodes (33): FLXCardFooter, .body, FLXItem, FLXItemActions, .body, FLXItemContent, .body, FLXItemDescription (+25 more)

### Community 91 - "CodingKeys"
Cohesion: 0.15
Nodes (12): CodingKeys, driveDataPath, enableOutputToInputSync, extraArgs, idleStopMinutes, installVideoNodes, language, openMode (+4 more)

### Community 93 - ".text"
Cohesion: 0.11
Nodes (41): FLXBadge, FLXButton, FLXCard, FLXCardContent, .body, FLXCardHeader, .body, FLXCardTitle (+33 more)

### Community 94 - "String"
Cohesion: 0.07
Nodes (18): AppState, .accentColor, .macroStageIndex, .symbolName, GPUType, .vramSpecBadge, String, .emailInitials (+10 more)

### Community 95 - "TelemetryServiceError"
Cohesion: 0.18
Nodes (4): TelemetryServiceError, httpStatus, invalidHTTPResponse, invalidPayload

### Community 96 - "ColabSessionRecord"
Cohesion: 0.10
Nodes (14): ColabSessionRecord, .name, BrowserOpening, ColabSessionDiscovery, CommandTimeoutError, timedOut, CommandTimeoutExecutor, LocalHealthProbing (+6 more)

### Community 98 - "FLXSecureField"
Cohesion: 0.08
Nodes (20): FLXSecureField, .body, .borderColor, .borderWidth, FLXSecureFieldMetrics, .body, AnyFLXTextFieldGroupStyle, EnvironmentValues (+12 more)

### Community 99 - "targets"
Cohesion: 0.20
Nodes (10): targets, build, run, test, config, schemes, ComfyColab, name (+2 more)

### Community 100 - "ModelDownloadError"
Cohesion: 0.22
Nodes (8): ModelDownloadError, cancelled, commandFailed, controlSocketUnavailable, downloadAlreadyInProgress, .errorDescription, invalidRequest, sessionNotReady

### Community 106 - "project.yml"
Cohesion: 0.22
Nodes (8): macOS, name, options, bundleIdPrefix, createIntermediateGroups, deploymentTarget, settings, targets

### Community 107 - "ComfyColab"
Cohesion: 0.25
Nodes (8): dependencies, platform, settings, sources, type, embed, excludes, ComfyColab

### Community 110 - "ComfyColabCore"
Cohesion: 0.29
Nodes (7): platform, settings, sources, type, sources, path, ComfyColabCore

### Community 114 - "ComfyColabCoreTests"
Cohesion: 0.33
Nodes (6): dependencies, platform, settings, type, target, ComfyColabCoreTests

### Community 130 - "AnyFLXBadgeStyle"
Cohesion: 0.08
Nodes (20): .body, FLXBadgeVariant, destructive, outline, primary, secondary, AnyFLXBadgeStyle, EnvironmentValues (+12 more)

### Community 299 - "FLXProgressViewVariant"
Cohesion: 0.09
Nodes (16): .body, FLXProgressViewVariant, destructive, primary, secondary, AnyFLXProgressViewStyle, EnvironmentValues, .flxProgressViewStyleOverride (+8 more)

### Community 300 - ".refreshPreFlight"
Cohesion: 0.10
Nodes (7): .accountQuickSwitcherMenuContent, .body, SavedAccountStoring, ColabAuthError, .errorDescription, signOutFailed, ColabAuthServicing

### Community 301 - "AnyFLXCollapsibleStyle"
Cohesion: 0.09
Nodes (13): FLXCollapsible, .body, .isExpanded, AnyFLXCollapsibleStyle, EnvironmentValues, .flxCollapsibleStyleOverride, FLXCollapsibleMetrics, FLXCollapsibleStyle (+5 more)

### Community 302 - "FLXRadiusScale"
Cohesion: 0.08
Nodes (16): FLXTheme, EnvironmentValues, .flxTheme, FLXThemeKey, View, FLXBorderWidth, FLXColorTokens, FLXRadiusScale (+8 more)

### Community 303 - "comfyColab_Notebook/comfycolab/tunnel.py"
Cohesion: 0.10
Nodes (13): build_comfyui_launch_args(), check_port_open(), cloudflare_tunnel(), _on_line(), _drain_stream(), kill_existing_processes(), run_comfyui(), show_ssh_tailscale_card() (+5 more)

### Community 304 - "AnyFLXFieldLabelStyle"
Cohesion: 0.11
Nodes (13): .body, FLXFieldLabelOrientation, horizontal, vertical, AnyFLXFieldLabelStyle, EnvironmentValues, .flxFieldLabelStyleOverride, FLXFieldLabelStyle (+5 more)

### Community 305 - ".savedAccountsCard"
Cohesion: 0.12
Nodes (14): FLXEmpty, FLXEmptyContent, .body, FLXEmptyDescription, FLXEmptyHeader, .body, FLXEmptyMedia, FLXEmptyMediaVariant (+6 more)

### Community 306 - "FLXSkeletonStyle.swift"
Cohesion: 0.13
Nodes (13): .body, AnyFLXSkeletonStyle, EnvironmentValues, .flxSkeletonStyle, FLXDefaultSkeletonStyle, FLXDefaultSkeletonStyleBody, .body, .opacity (+5 more)

### Community 307 - "FLXTypography"
Cohesion: 0.11
Nodes (16): FLXFontModifier, FLXTypography, body, callout, caption, caption2, footnote, headline (+8 more)

### Community 308 - ".raceTunnelReadinessOrExit"
Cohesion: 0.19
Nodes (5): TaskBag, TunnelAttemptOutcome, exited, ready, TunnelRaceCoordinator

### Community 309 - "FLXTextEditor"
Cohesion: 0.12
Nodes (12): FLXTextEditor, .baseHeight, .body, .borderColor, .borderWidth, .height, FLXTextEditorMetrics, .textVerticalInset (+4 more)

### Community 310 - "SwiftUI"
Cohesion: 0.16
Nodes (5): AppKit, Combine, FLXToggle, SwiftUI, WebKit

### Community 311 - "AnyFLXAvatarStyle"
Cohesion: 0.19
Nodes (8): .body, AnyFLXAvatarStyle, EnvironmentValues, .flxAvatarStyle, FLXAvatarStyle, FLXAvatarStyleKey, FLXDefaultAvatarStyle, View

### Community 312 - "FLXAvatarSize"
Cohesion: 0.16
Nodes (13): FLXAvatarBadge, .body, FLXAvatarGroupCount, .body, FLXAvatarGroupCountBody, .body, FLXAvatarSize, .badgeDiameter (+5 more)

### Community 313 - "AnyFLXToggleStyle"
Cohesion: 0.18
Nodes (7): .body, AnyFLXToggleStyle, EnvironmentValues, .flxToggleStyleOverride, FLXToggleStyle, FLXToggleStyleOverrideKey, View

### Community 314 - "Foundation"
Cohesion: 0.23
Nodes (7): MockFetcherError, connectionRefused, ComfyColabCore, Darwin, Foundation, UserNotifications, XCTest

### Community 315 - "FLXAvatar.swift"
Cohesion: 0.15
Nodes (9): FLXAvatar, FLXAvatarFallback, .body, FLXAvatarGroup, .body, FLXAvatarImage, .body, FLXAvatarMetrics (+1 more)

### Community 316 - "FLXItemStyle.swift"
Cohesion: 0.19
Nodes (12): FLXDefaultItemStyleBody, .backgroundColor, .body, .borderColor, .padding, FLXItemDescriptionStyleKey, FLXItemMediaStyleKey, FLXItemMetrics (+4 more)

### Community 317 - "View"
Cohesion: 0.19
Nodes (10): FLXDefaultItemDescriptionStyleBody, .body, FLXDefaultItemSeparatorStyleBody, .body, FLXDefaultItemTitleStyleBody, .body, FLXItemDescriptionStyleConfiguration, FLXItemSeparatorStyleConfiguration (+2 more)

### Community 318 - "FLXButtonStyleBody"
Cohesion: 0.18
Nodes (8): FLXButtonStyleBody, .backgroundColor, .borderColor, .foregroundColor, .isDestructive, .primaryBackground, .secondaryBackground, .variantForeground

### Community 319 - "FLXTextField"
Cohesion: 0.19
Nodes (6): FLXTextField, .body, .borderColor, .borderWidth, FLXTextFieldMetrics, .body

### Community 320 - "AnyFLXButtonStyle"
Cohesion: 0.24
Nodes (7): .body, AnyFLXButtonStyle, EnvironmentValues, .flxButtonStyleOverride, FLXButtonStyle, FLXButtonStyleOverrideKey, View

### Community 321 - "AnyView"
Cohesion: 0.21
Nodes (6): .body, AnyFLXItemSeparatorStyle, FLXDefaultItemSeparatorStyle, FLXItemSeparatorStyle, Content, .body

### Community 322 - "Configuration"
Cohesion: 0.29
Nodes (4): .body, AnyFLXItemMediaStyle, FLXDefaultItemMediaStyle, FLXItemMediaStyle

### Community 323 - "AnyFLXItemStyle"
Cohesion: 0.27
Nodes (4): .body, AnyFLXItemStyle, FLXDefaultItemStyle, FLXItemStyle

### Community 324 - "AnyFLXItemDescriptionStyle"
Cohesion: 0.24
Nodes (4): .body, AnyFLXItemDescriptionStyle, FLXDefaultItemDescriptionStyle, FLXItemDescriptionStyle

### Community 325 - "Codable"
Cohesion: 0.25
Nodes (6): DiscoverySource, cli, sessionsJson, DownloadMode, batch, single

### Community 326 - "AnyFLXItemTitleStyle"
Cohesion: 0.28
Nodes (4): .body, AnyFLXItemTitleStyle, FLXDefaultItemTitleStyle, FLXItemTitleStyle

### Community 327 - "FLXButtonVariant"
Cohesion: 0.25
Nodes (6): FLXButtonVariant, ghost, link, outline, primary, secondary

### Community 329 - "get_colab_secret"
Cohesion: 0.29
Nodes (4): get_colab_secret(), _get_tokens_path(), resolve_ssh_keys(), resolve_tailscale_auth_key()

### Community 331 - "FLXDefaultItemMediaStyleBody"
Cohesion: 0.29
Nodes (6): FLXDefaultItemMediaStyleBody, .body, .mediaDiameter, FLXItemMediaStyleConfiguration, Content, .body

### Community 332 - "FLXDefaultAvatarStyleBody"
Cohesion: 0.33
Nodes (5): FLXAvatarStyleConfiguration, Content, .body, FLXDefaultAvatarStyleBody, .body

### Community 334 - "EnvironmentValues"
Cohesion: 0.33
Nodes (6): EnvironmentValues, .flxItemDescriptionStyle, .flxItemMediaStyle, .flxItemSeparatorStyle, .flxItemStyle, .flxItemTitleStyle

## Knowledge Gaps
- **623 isolated node(s):** `overview`, `workspace`, `account`, `logs`, `.id` (+618 more)
  These have ≤1 connection - possible missing edges. (Counts symbols only; 1473 node(s) total have ≤1 connection when file, concept and rationale nodes are included.)
- **268 thin communities (<3 nodes) omitted from report** — run `graphify query` to explore isolated nodes.

## Suggested Questions
_Questions this graph is uniquely positioned to answer:_

- **Why does `AppLanguage` connect `AppLanguage` to `Coordinator`, `ModelDownloadError`, `Codable`, `AppSettings`, `SettingsView`, `AppController`, `ComfyWebView`, `PTYOutputParser`, `AppError`, `PTYSessionState`, `DashboardView`, `String`, `ModelDownloaderSheet`, `NotifyingIdleWatchdogAdapter`, `.text`, `AuthPromptSheet`?**
  _High betweenness centrality (0.151) - this node is a cross-community bridge._
- **Are the 39 inferred relationships involving `ColabOrchestrator` (e.g. with `.bindOrchestratorState()` and `.body`) actually correct?**
  _`ColabOrchestrator` has 39 INFERRED edges - model-reasoned connections that need verification._
- **What connects `overview`, `workspace`, `account` to the rest of the system?**
  _623 weakly-connected nodes found - possible missing edges._
- **Should `SavedColabAccount` be split into smaller, more focused modules?**
  _Cohesion score 0.09216255442670537 - nodes in this community are weakly interconnected._
- **Why does `AppStringKey` connect `AppStringKey` to `Equatable`, `PTYSessionState`, `AppStrings`, `AppLanguage`, `.text`?**
  _High betweenness centrality (0.132) - this node is a cross-community bridge._
- **Should `ComfyColab_App/scripts/local_connect.py` be split into smaller, more focused modules?**
  _Cohesion score 0.09523809523809523 - nodes in this community are weakly interconnected._
- **Why does `SwiftUI` connect `SwiftUI` to `AnyFLXBadgeStyle`, `AppController`, `FLXEmptyStyle.swift`, `View`, `FLXProgressViewVariant`, `AnyFLXCollapsibleStyle`, `FLXFormFieldStyle.swift`, `FLXRadiusScale`, `AnyFLXFieldLabelStyle`, `.savedAccountsCard`, `FLXSkeletonStyle.swift`, `FLXTypography`, `FLXTextEditor`, `AnyFLXAvatarStyle`, `AnyFLXToggleStyle`, `FLXAvatar.swift`, `FLXItemStyle.swift`, `FLXTextField`, `AnyFLXButtonStyle`, `.telemetryStripBody`, `FLXButtonVariant`, `SettingsView`, `FLXCardStyle.swift`, `FLXToggleStyleBody`, `View`, `.text`, `FLXSecureField`?**
  _High betweenness centrality (0.104) - this node is a cross-community bridge._