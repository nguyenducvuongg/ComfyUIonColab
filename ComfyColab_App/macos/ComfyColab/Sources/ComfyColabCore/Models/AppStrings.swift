import Foundation

/// Exhaustive keys for localized UI labels, statuses, notifications, and error messages.
public enum AppStringKey: CaseIterable, Sendable {
    // App & Disclosure
    case appName
    case appSubtitle
    case paidColabDisclosure

    // Lifecycle Statuses
    case statusIdle
    case statusPreFlight
    case statusWaitingForColabAuth
    case statusProvisioning
    case statusWaitingForDriveAuth
    case statusBootstrapping
    case statusReady
    case statusReconnecting
    case statusStopping
    case statusError

    // Bootstrap Stages
    case stageRepoSync
    case stageDriveCheck
    case stageComfyCore
    case stageTrainingEnv
    case stageSymlinks
    case stagePatches
    case stageTrainingSync
    case stageCustomNodes
    case stageLaunching
    case stageReady

    // Navigation & Sections
    case navOverview
    case navWorkspace
    case navDrive
    case navLogs

    // Pre-Flight Checks
    case preFlightTitle
    case preFlightColabCLI
    case preFlightSSHKey
    case preFlightCLISettings
    case preFlightReady
    case preFlightMissingAction
    case preFlightInstalling
    case preFlightRefreshAction
    case preFlightUvMissingHint
    case preFlightInstallCLIShort
    case preFlightGenerateSSHKey
    case preFlightApplyCLISettings

    // Primary Actions & Dashboard
    case gpuSectionTitle
    case gpuTypeLabel
    case highMemToggle
    case startGPUButton
    case stopGPUButton
    case forceStopButton
    case retryButton
    case openComfyUIButton
    case openExternalBrowserButton
    case reattachBannerTitle
    case reattachBannerSubtitle
    case reattachButton
    case reattachCheckButton
    case stopExistingSessionButton
    case sessionHardwareLabel
    case openModeLabel
    case idleWatchdogLabel
    case idleWatchdogDisabled
    case minutesUnit
    case progressStepsTitle
    case stepEnvCheck
    case stepProvisioning
    case stepDriveMount
    case stepComfyBootstrap
    case workspaceTitle
    case workspaceWaitingSubtitle
    case workspaceExternalModeTitle
    case workspaceExternalModeSubtitle
    case workspaceSwitchToEmbeddedButton
    case localEndpointLabel
    case sessionNameLabel
    case activeSessionNotice
    case reconnectBannerText

    // Auth Sheets
    case colabAuthTitle
    case colabAuthInstruction
    case colabAuthCodePlaceholder
    case colabAuthOpenBrowser
    case colabAuthSubmit
    case colabAuthPasteButton
    case driveAuthTitle
    case driveAuthPressEnterInstruction
    case driveAuthPasteCodeInstruction
    case driveAuthCodePlaceholder
    case driveAuthConfirmButton
    case driveAuthCountdownLabel
    case authNoURLHint
    case authTimeoutWarning
    case cancelButton

    // Telemetry & Menu Bar
    case telemetryTitle
    case telemetryGPULabel
    case telemetryVRAMLabel
    case telemetryRAMLabel
    case telemetryQueueLabel
    case telemetryIdleLabel
    case telemetryUptimeLabel
    case telemetryQueueRunning
    case telemetryQueuePending
    case telemetryQueueIdle
    case telemetryPausedBadge
    case telemetryWaitingData
    case menuBarOpenDashboardButton
    case menuBarSettingsButton
    case menuBarQuitButton

    // Idle Watchdog & Quit/Sleep Safety
    case idleWarningNotificationTitle
    case idleWarningNotificationBody
    case idleAutoStopNotificationTitle
    case idleAutoStopNotificationBody
    case quitConfirmTitle
    case quitConfirmMessage
    case quitStopAndExitButton
    case quitKeepRunningAndExitButton
    case quitCancelButton
    case sleepWarningNotificationTitle
    case sleepWarningNotificationBody

    // Settings
    case settingsTitle
    case settingsColabSectionTitle
    case settingsSyncSectionTitle
    case settingsAppSectionTitle
    case settingsSessionName
    case settingsDriveDataPath
    case settingsPreferredLocalPort
    case settingsExtraArgs
    case settingsExtraArgsPlaceholder
    case settingsIdleStopMinutes
    case settingsUpdateNodes
    case settingsInstallVideoNodes
    case settingsUseDriveBackup
    case settingsOutputToInputSync
    case settingsOpenMode
    case settingsOpenModeExternal
    case settingsOpenModeEmbedded
    case settingsLanguage
    case settingsSaveButton
    case settingsResetButton
    case settingsSavedToast
    case settingsValidationInvalidSession
    case settingsValidationInvalidDrivePath
    case settingsValidationInvalidPort
    case settingsValidationInvalidIdle

    // Embedded WebView
    case webViewReload
    case webViewBack
    case webViewForward
    case webViewResetZoom
    case webViewDownloading
    case webViewDownloadSavedTitle
    case webViewDownloadSavedBody
    case webViewDownloadFailed
    case webViewRevealInFinder
    case webViewJSAlertTitle
    case webViewJSConfirmTitle
    case webViewJSPromptTitle
    case webViewOK

    // Model Downloader
    case downloaderTitle
    case downloaderSubtitle
    case downloaderButton
    case downloaderModeLabel
    case downloaderModeSingle
    case downloaderModeBatch
    case downloaderUrlLabel
    case downloaderUrlPlaceholder
    case downloaderFolderLabel
    case downloaderCustomFolderOption
    case downloaderCustomFolderLabel
    case downloaderCustomFolderPlaceholder
    case downloaderCustomFilenameLabel
    case downloaderCustomFilenamePlaceholder
    case downloaderBatchHelp
    case downloaderBatchPlaceholder
    case downloaderCredentialsTitle
    case downloaderCivitaiKeyLabel
    case downloaderCivitaiKeyPlaceholder
    case downloaderHfTokenLabel
    case downloaderHfTokenPlaceholder
    case downloaderSkipExisting
    case downloaderStartButton
    case downloaderCancelDownloadButton
    case downloaderCloseButton
    case downloaderTokenRedactedNote
    case downloaderDownloadingStatus
    case downloaderSuccessStatus
    case downloaderValidationInvalidUrl
    case downloaderValidationInvalidFilename
    case downloaderValidationInvalidFolder
    case downloaderValidationEmptyBatch
    case downloaderSessionNotReadyNote

    // Log Console
    case logConsoleTitle
    case logConsoleClear
    case logConsoleCopy
    case logConsoleCopied
    case logConsoleEmpty
    case logConsoleSearchPlaceholder
    case logConsoleAutoScroll
    case logConsoleShow
    case logConsoleHide
    case logConsoleLevelAll
    case logConsoleLevelStages
    case logConsoleLevelErrors

    // Errors
    case errorCliMissing
    case errorSshKeyGenerationFailed
    case errorColabAuthFailed
    case errorDriveMountTimeout
    case errorGpuUnavailable
    case errorFreeTierRestricted
    case errorSshConcurrencyLimit429
    case errorLocalPortBusy
    case errorBootstrapFailed
    case errorUnknown

    case navAccount

    case accountSectionTitle
    case accountSectionSubtitle
    case accountSignedInBadge
    case accountSignedOutBadge
    case accountCheckingBadge
    case accountSignInButton
    case accountSignOutButton
    case accountRefreshButton
    case accountEmailLabel
    case accountProviderLabel
    case accountExpiryLabel
    case accountUsageLabel
    case accountNotSignedInHint
    case accountCancelSignInButton
    case accountSignInCardNote
    case accountSessionsCardTitle
    case accountSessionsEmptyHint

    case quitStopFailedTitle
    case quitStopFailedMessage
    case quitForceExitNowButton
    case quitReturnToAppButton

    case authStep1
    case authStep2
    case authStep3
    case authSubmittingButton

    case telemetryComputeUnitsLabel
    case telemetryBurnRateLabel
    case telemetryEstRemainingLabel
    case telemetryAssignmentsLabel
    case telemetryRefreshUsageButton
    case telemetryUsageUnavailable

    case accountSavedListTitle
    case accountSavedListSubtitle
    case accountSavedEmptyHint
    case accountAddAnotherButton
    case accountSwitchButton
    case accountActiveBadge
    case accountRemoveButton
    case accountSwitchBlockedBySession
    case accountSwitchExpiredHint
    case accountSwitchingStatus
    case accountQuickSwitchTitle

    // App Auto-Update
    case updateMenuButton
    case updateSheetTitle
    case updateCurrentVersionLabel
    case updateLatestVersionLabel
    case updateCheckingStatus
    case updateUpToDateStatus
    case updateAvailableStatus
    case updateDownloadingStatus
    case updateInstallingStatus
    case updateCheckButton
    case updateInstallAndRelaunchButton
    case updateOpenReleasePageButton
    case updateDownloadDMGManuallyButton
    case updateReleaseNotesTitle
    case updateBlockedByActiveSession
    case updateAutoCheckToggle
    case updateSectionTitle
    case updateBadgeShort
    case updateErrorNetwork
    case updateErrorRateLimited
    case updateErrorChecksumMismatch
    case updateErrorNoDMGAsset
    case updateErrorInstallFailed
    case updateOpenedDMGHint

    // ComfyReel Opt-In & Dual Workspace
    case settingsInstallComfyReel
    case settingsInstallComfyReelNote
    case workspaceModeComfyUI
    case workspaceModeComfyReel
    case workspaceModeSplit
    case workspacePopOutComfyReel
    case workspaceComfyReelDisabledHint
    case comfyReelPopoutWindowTitle
    case comfyReelPopoutEmptyTitle
    case comfyReelPopoutEmptyBody

    // Tailscale Hybrid & Phone VCam QR
    case settingsTailscaleSectionTitle
    case settingsTailscaleEnable
    case settingsTailscaleEnableNote
    case settingsTailscaleHostname
    case settingsTailscaleHostnameValidation
    case settingsTailscaleAuthKey
    case settingsTailscaleAuthKeyPlaceholder
    case settingsTailscaleKeySavedBadge
    case settingsTailscaleClearKeyButton
    case settingsTailscaleAuthKeyNote
    case settingsPreferTailscaleURL
    case workspaceRouteSSH
    case workspaceRouteTailscale
    case workspaceRouteTooltip
    case phoneVCamButton
    case phoneVCamSheetTitle
    case phoneVCamSheetSubtitle
    case phoneVCamTargetLabel
    case phoneVCamTargetComfyReel
    case phoneVCamTargetComfyUI
    case phoneVCamHttpsBadge
    case phoneVCamHttpWarning
    case phoneVCamCopyURLButton
    case phoneVCamCopiedToast
    case phoneVCamOpenBrowserButton
    case phoneVCamSetupGuide

    // Session Termination & Post-Stop Audit
    case stopAllSessionsButton
    case stopAllSessionsConfirmTitle
    case stopAllSessionsConfirmBody
    case stopAllSessionsConfirmAction
    case verifySessionsStoppedButton
    case orphanedSessionBadge
    case orphanedSessionTitle
    case stopVerificationClearTitle
    case stopVerificationClearDetail
    case stopVerificationRemainingTitle
    case stopVerificationRemainingHint
    case stopVerificationUnverifiedTitle
    case unlistedAssignmentsWarning

    // Toolbar & WebView Polish
    case settingsTailscaleSavedButDisabledHint
    case workspaceHideToolbarButton
    case workspaceShowToolbarButton
    case toolbarModelsShort

    // Optimization Suite (Phase 2)
    case bootProfileLabel
    case bootProfileFast
    case bootProfileBalanced
    case bootProfileFull
    case bootProfileCustom
    case vramPresetLabel
    case vramPresetAuto
    case vramPresetLow
    case vramPresetNormal
    case vramPresetHigh
    case vramPresetManual
    case sageAttentionToggle
    case sageAttentionUnsupportedHint
    case optimizationAdvisorTitle
    case storageHealthLabel
    case storageCleanupButton
    case storageCleanupConfirmTitle
    case storageCleanupConfirmAction
    case storageCleanupDoneStatus
    case bootTotalDurationLabel

    // Drive Explorer (Phase 3)
    case driveExplorerTitle
    case driveDisconnectedTitle
    case driveDisconnectedBody
    case driveUploadFilesButton
    case driveUploadFolderButton
    case driveNewFolderButton
    case driveRefreshButton
    case driveSearchPlaceholder
    case driveDownloadButton
    case driveRenameButton
    case driveDeleteButton
    case driveCopyPathButton
    case driveSaveTextButton
    case driveProtectedBadge
    case driveUseAsDatasetButton
    case driveEmptyFolderHint
    case driveNewFolderTitle
    case driveNewFileButton
    case driveNewFileTitle
    case driveMoveButton
    case driveMoveTitle
    case driveCreateCaptionButton
    case driveSelectModeButton
    case driveBatchDeleteButton
    case driveDrawerToggleButton
    case driveRenameTitle
    case driveDeleteConfirmTitle

    // LoRA Training Studio (Phase 4)
    case sessionModeLabel
    case sessionModeComfyTitle
    case sessionModeComfySubtitle
    case sessionModeTrainingTitle
    case sessionModeTrainingSubtitle
    case startTrainingButton
    case trainingModelFamilyLabel
    case trainingModalityImage
    case trainingModalityVideo
    case trainingModalityMusic
    case trainingObjectiveLabel
    case trainingTriggerWordLabel
    case trainingTriggerWordPlaceholder
    case trainingPresetPreviewLabel
    case trainingEngineLabel
    case trainingEngineRecommendedBadge
    case trainingDatasetPathLabel
    case trainingAutoStopToggle
    case trainingPersistHFCacheToggle
    case trainingGuardBannerTitle
    case trainingCancelAutoStopButton
    case trainingStatusLabel
    case trainingStatusIdle
    case trainingStatusRunning
    case trainingStatusSyncing
    case trainingStatusCompleted
    case trainingExportedLoraLabel

    // LoRA Training Studio (allocate → prepare → confirm)
    case trainingStudioTitle
    case trainingStudioSetupGpu
    case trainingStudioSetupDrive
    case trainingStudioSetupFolders
    case trainingStudioSetupEnv
    case trainingStudioSetupDatasets
    case trainingStudioModeAuto
    case trainingStudioModeManual
    case trainingStudioTrainWithTemplate
    case trainingStudioConfirmAndTrain
    case trainingStudioIdleTimer
    case trainingStudioEmptyDataset
    case trainingStudioRunNameLabel
    case trainingStudioLaunching
    case trainingStudioRunning
    case trainingStudioPreparing
    case trainingStudioRankLabel
    case trainingStudioAlphaLabel
    case trainingStudioLearningRateLabel
    case trainingStudioStepsLabel
    case trainingStudioResolutionLabel
    case trainingStudioGraceLabel
    case trainingStudioFreeGPUButton
    case trainingStudioNewFolderButton
    case trainingStudioImagesCaptions
    case trainingStudioDatasetsFound
    case trainingStudioDatasetLabel
    case trainingStudioProgressTitle
    case trainingStudioCompletedTitle
    case trainingStudioFailedTitle
    case trainingStudioRefreshButton
    case trainingStudioInvalidForm
    case trainingTemplateFluxTitle
    case trainingTemplateFluxSubtitle
    case trainingTemplateKreaTitle
    case trainingTemplateKreaSubtitle
    case trainingCaptionTitle
    case trainingCaptionSubtitle
    case trainingCaptionModelLabel
    case trainingCaptionStartButton
    case trainingCaptionOverwriteToggle
    case trainingCaptionProgressFormat
    case trainingCaptionDoneFormat
    case trainingCaptionNonePending
    case trainingCaptionTriggerHint
    case trainingCaptionNoTunnelError
    case highMemUnsupportedHint
    case gpuUnavailableRecoveryHint
    case gpuCleanAndRetryButton
    case gpuFallbackButtonFormat
}

/// Provides Vietnamese (primary) and English (secondary) copy for every UI string.
public enum AppStrings {
    public static func text(_ key: AppStringKey, language: AppLanguage = .vi) -> String {
        switch language {
        case .vi:
            return viText(key)
        case .en:
            return enText(key)
        }
    }

    private static func viText(_ key: AppStringKey) -> String {
        switch key {
        case .appName: return "ComfyColab"
        case .appSubtitle: return "Điều phối GPU Google Colab cho ComfyUI"
        case .paidColabDisclosure: return "Yêu cầu tài khoản Google Colab trả phí (Colab Pro, Pro+ hoặc Compute Units Pay-as-you-go) để bật kết nối SSH từ xa."

        case .statusIdle: return "Sẵn sàng khởi chạy"
        case .statusPreFlight: return "Đang kiểm tra môi trường..."
        case .statusWaitingForColabAuth: return "Đang chờ xác thực tài khoản Colab"
        case .statusProvisioning: return "Đang cấp phát GPU trên Colab..."
        case .statusWaitingForDriveAuth: return "Đang chờ cấp quyền Google Drive"
        case .statusBootstrapping: return "Đang chuẩn bị ComfyUI trên GPU..."
        case .statusReady: return "ComfyUI đã sẵn sàng"
        case .statusReconnecting: return "Đang nối lại đường truyền SSH..."
        case .statusStopping: return "Đang dừng GPU và đóng phiên..."
        case .statusError: return "Đã xảy ra lỗi"

        case .stageRepoSync: return "Đồng bộ mã nguồn ComfyUIonColab..."
        case .stageDriveCheck: return "Kiểm tra kho dữ liệu MyDrive/ComfyUI_Data..."
        case .stageComfyCore: return "Cài đặt nhân ComfyUI và thư viện hệ thống..."
        case .stageTrainingEnv: return "Cài đặt môi trường LoRA Training (venv cô lập)..."
        case .stageSymlinks: return "Liên kết models, input, output và workflows..."
        case .stagePatches: return "Áp dụng bản vá tương thích và tối ưu..."
        case .stageTrainingSync: return "Chuẩn bị thư mục dataset, preset và đồng bộ checkpoint..."
        case .stageCustomNodes: return "Khôi phục và cập nhật Custom Nodes..."
        case .stageLaunching: return "Khởi động máy chủ ComfyUI trên GPU..."
        case .stageReady: return "Máy chủ ComfyUI đã sẵn sàng"

        case .navOverview: return "Tổng quan phiên"
        case .navWorkspace: return "Không gian ComfyUI"
        case .navDrive: return "Thư mục Drive"
        case .navLogs: return "Nhật ký hệ thống"

        case .preFlightTitle: return "Kiểm tra môi trường máy Mac"
        case .preFlightColabCLI: return "Công cụ google-colab-cli (colab)"
        case .preFlightSSHKey: return "Khóa SSH Ed25519 (~/.ssh/id_ed25519)"
        case .preFlightCLISettings: return "Cấu hình colab-cli (tắt kiểm tra cập nhật nền)"
        case .preFlightReady: return "Môi trường đã sẵn sàng"
        case .preFlightMissingAction: return "Cài đặt & sửa tự động"
        case .preFlightInstalling: return "Đang cài đặt thành phần còn thiếu..."
        case .preFlightRefreshAction: return "Kiểm tra lại"
        case .preFlightUvMissingHint: return "Cần công cụ `uv` (Homebrew: `brew install uv`) để cài đặt tự động `colab`."
        case .preFlightInstallCLIShort: return "Cài colab"
        case .preFlightGenerateSSHKey: return "Tạo khóa SSH"
        case .preFlightApplyCLISettings: return "Cập nhật cấu hình"

        case .gpuSectionTitle: return "Cấu hình phần cứng GPU"
        case .gpuTypeLabel: return "Loại GPU"
        case .highMemToggle: return "Bộ nhớ cao (High-RAM)"
        case .startGPUButton: return "Khởi chạy GPU & ComfyUI"
        case .stopGPUButton: return "Dừng GPU"
        case .forceStopButton: return "Dừng khẩn cấp"
        case .retryButton: return "Thử lại"
        case .openComfyUIButton: return "Mở ComfyUI"
        case .openExternalBrowserButton: return "Mở trên trình duyệt ngoài"
        case .reattachBannerTitle: return "Phát hiện phiên Colab đang hoạt động"
        case .reattachBannerSubtitle: return "Có thể nối lại trực tiếp mà không tạo thêm máy chủ GPU mới."
        case .reattachButton: return "Nối lại phiên này"
        case .reattachCheckButton: return "Kiểm tra phiên cũ"
        case .stopExistingSessionButton: return "Dừng phiên cũ"
        case .sessionHardwareLabel: return "Phần cứng"
        case .openModeLabel: return "Chế độ mở ComfyUI"
        case .idleWatchdogLabel: return "Tự dừng khi rảnh"
        case .idleWatchdogDisabled: return "Tắt"
        case .minutesUnit: return "phút"
        case .progressStepsTitle: return "Tiến trình phiên làm việc"
        case .stepEnvCheck: return "Môi trường"
        case .stepProvisioning: return "Cấp phát GPU"
        case .stepDriveMount: return "Gắn Drive"
        case .stepComfyBootstrap: return "Khởi chạy ComfyUI"
        case .workspaceTitle: return "Không gian ComfyUI tích hợp"
        case .workspaceWaitingSubtitle: return "Khởi chạy GPU và hoàn tất kết nối để sử dụng giao diện ComfyUI trực tiếp tại đây."
        case .workspaceExternalModeTitle: return "Đang bật chế độ trình duyệt ngoài"
        case .workspaceExternalModeSubtitle: return "ComfyUI đang mở qua trình duyệt mặc định. Bạn có thể mở ngay hoặc chuyển sang cửa sổ tích hợp trong app."
        case .workspaceSwitchToEmbeddedButton: return "Chuyển sang cửa sổ tích hợp"
        case .localEndpointLabel: return "Địa chỉ cục bộ"
        case .sessionNameLabel: return "Phiên"
        case .activeSessionNotice: return "Đang chạy"
        case .reconnectBannerText: return "Đang tự khôi phục đường truyền SSH — tác vụ render trên GPU vẫn an toàn."

        case .colabAuthTitle: return "Xác thực tài khoản Google Colab"
        case .colabAuthInstruction: return "Đăng nhập Google trên trình duyệt vừa mở, sao chép mã xác thực và dán vào ô bên dưới:"
        case .colabAuthCodePlaceholder: return "Dán mã xác thực OAuth tại đây..."
        case .colabAuthOpenBrowser: return "Mở lại trang xác thực"
        case .colabAuthSubmit: return "Xác nhận mã"
        case .colabAuthPasteButton: return "Dán từ Clipboard"
        case .driveAuthTitle: return "Cấp quyền gắn kết Google Drive"
        case .driveAuthPressEnterInstruction: return "Hoàn tất cấp quyền Google Drive trên trình duyệt vừa mở, sau đó nhấn Tiếp tục bên dưới."
        case .driveAuthPasteCodeInstruction: return "Sao chép mã cấp quyền Google Drive từ trình duyệt và dán vào ô bên dưới:"
        case .driveAuthCodePlaceholder: return "Dán mã cấp quyền Google Drive..."
        case .driveAuthConfirmButton: return "Tiếp tục"
        case .driveAuthCountdownLabel: return "Thời gian còn lại"
        case .authNoURLHint: return "Kiểm tra tab trình duyệt vừa tự động mở hoặc xem chi tiết trong nhật ký."
        case .authTimeoutWarning: return "Phiên chờ sẽ tự hủy nếu quá 120 giây để tránh treo tiến trình."
        case .cancelButton: return "Hủy"

        case .telemetryTitle: return "Giám sát tài nguyên GPU"
        case .telemetryGPULabel: return "GPU"
        case .telemetryVRAMLabel: return "VRAM"
        case .telemetryRAMLabel: return "RAM"
        case .telemetryQueueLabel: return "Hàng đợi"
        case .telemetryIdleLabel: return "Thời gian rảnh"
        case .telemetryUptimeLabel: return "Thời gian chạy"
        case .telemetryQueueRunning: return "đang chạy"
        case .telemetryQueuePending: return "đang chờ"
        case .telemetryQueueIdle: return "Rảnh"
        case .telemetryPausedBadge: return "Tạm dừng đếm"
        case .telemetryWaitingData: return "Đang đồng bộ chỉ số từ ComfyUI..."
        case .menuBarOpenDashboardButton: return "Mở bảng điều khiển"
        case .menuBarSettingsButton: return "Cài đặt..."
        case .menuBarQuitButton: return "Thoát ComfyColab"

        case .idleWarningNotificationTitle: return "GPU sắp tự động dừng"
        case .idleWarningNotificationBody: return "ComfyUI đã rảnh liên tục và sẽ tự tắt GPU sau 2 phút nữa để tiết kiệm Compute Units."
        case .idleAutoStopNotificationTitle: return "Đã tự động dừng GPU"
        case .idleAutoStopNotificationBody: return "Phiên GPU Colab đã được tắt tự động do hết thời gian rảnh cấu hình."
        case .quitConfirmTitle: return "Phiên GPU Colab vẫn đang chạy"
        case .quitConfirmMessage: return "Thoát mà không dừng GPU sẽ tiếp tục tiêu tốn Compute Units. Bạn muốn xử lý thế nào?"
        case .quitStopAndExitButton: return "Dừng GPU rồi thoát"
        case .quitKeepRunningAndExitButton: return "Giữ GPU chạy nền và thoát"
        case .quitCancelButton: return "Ở lại ứng dụng"
        case .sleepWarningNotificationTitle: return "Máy Mac sắp ngủ trong khi GPU đang chạy"
        case .sleepWarningNotificationBody: return "Tiến trình ComfyUI trên Colab vẫn tiếp tục chạy; ứng dụng sẽ tự nối lại SSH khi máy thức dậy."

        case .settingsTitle: return "Cài đặt ComfyColab"
        case .settingsColabSectionTitle: return "Phiên & Google Colab"
        case .settingsSyncSectionTitle: return "Đồng bộ & Khởi động ComfyUI"
        case .settingsAppSectionTitle: return "Ứng dụng & An toàn Compute"
        case .settingsSessionName: return "Tên phiên Colab"
        case .settingsDriveDataPath: return "Đường dẫn kho Drive"
        case .settingsPreferredLocalPort: return "Cổng cục bộ ưu tiên"
        case .settingsExtraArgs: return "Tham số CLI ComfyUI bổ sung"
        case .settingsExtraArgsPlaceholder: return "Mặc định: --preview-method auto --enable-cors-header"
        case .settingsIdleStopMinutes: return "Tự dừng khi rảnh (phút, 0 để tắt)"
        case .settingsUpdateNodes: return "Tự động cập nhật Custom Nodes"
        case .settingsInstallVideoNodes: return "Cài đặt bộ Video Nodes mặc định"
        case .settingsUseDriveBackup: return "Dùng sao lưu Custom Nodes (.tar.zst)"
        case .settingsOutputToInputSync: return "Đồng bộ Output sang Input tức thì"
        case .settingsOpenMode: return "Chế độ mở ComfyUI"
        case .settingsOpenModeExternal: return "Trình duyệt mặc định"
        case .settingsOpenModeEmbedded: return "Cửa sổ tích hợp trong app"
        case .settingsLanguage: return "Ngôn ngữ giao diện"
        case .settingsSaveButton: return "Lưu cài đặt"
        case .settingsResetButton: return "Khôi phục mặc định"
        case .settingsSavedToast: return "Đã lưu cài đặt"
        case .settingsValidationInvalidSession: return "Tên phiên chỉ gồm chữ thường, số và dấu gạch ngang (2–32 ký tự)."
        case .settingsValidationInvalidDrivePath: return "Đường dẫn Drive phải bắt đầu bằng `/` và không chứa ký tự xuống dòng."
        case .settingsValidationInvalidPort: return "Cổng cục bộ phải nằm trong khoảng 1024–65535."
        case .settingsValidationInvalidIdle: return "Thời gian rảnh phải là 0 (tắt) hoặc từ 5 đến 240 phút."

        case .webViewReload: return "Tải lại"
        case .webViewBack: return "Quay lại"
        case .webViewForward: return "Tiến tới"
        case .webViewResetZoom: return "Đặt lại thu phóng 100%"
        case .webViewDownloading: return "Đang tải xuống"
        case .webViewDownloadSavedTitle: return "Đã tải tệp xuống"
        case .webViewDownloadSavedBody: return "Tệp đã được lưu vào thư mục Tải về (Downloads)."
        case .webViewDownloadFailed: return "Tải tệp thất bại"
        case .webViewRevealInFinder: return "Hiện trong Finder"
        case .webViewJSAlertTitle: return "Thông báo từ ComfyUI"
        case .webViewJSConfirmTitle: return "Xác nhận thao tác"
        case .webViewJSPromptTitle: return "Nhập thông tin"
        case .webViewOK: return "Đồng ý"

        case .downloaderTitle: return "Tải mô hình AI vào Google Drive"
        case .downloaderSubtitle: return "Tải trực tiếp vào MyDrive/ComfyUI_Data/models qua kết nối SSH đang hoạt động."
        case .downloaderButton: return "Tải Model"
        case .downloaderModeLabel: return "Chế độ tải"
        case .downloaderModeSingle: return "Đơn lẻ"
        case .downloaderModeBatch: return "Hàng loạt"
        case .downloaderUrlLabel: return "Đường dẫn tải (URL)"
        case .downloaderUrlPlaceholder: return "https://civitai.com/api/download/models/... hoặc https://huggingface.co/..."
        case .downloaderFolderLabel: return "Danh mục thư mục"
        case .downloaderCustomFolderOption: return "Thư mục tùy chỉnh..."
        case .downloaderCustomFolderLabel: return "Tên thư mục tùy chỉnh"
        case .downloaderCustomFolderPlaceholder: return "Ví dụ: diffusion_models hoặc custom_models"
        case .downloaderCustomFilenameLabel: return "Tên tệp tùy chọn (không bắt buộc)"
        case .downloaderCustomFilenamePlaceholder: return "Để trống để tự động nhận diện từ URL"
        case .downloaderBatchHelp: return "Mỗi dòng một mục dạng `folder | url | filename` (hoặc nhóm `[folder]` và `url | filename`)."
        case .downloaderBatchPlaceholder: return "checkpoints | https://example.com/model.safetensors | custom_name.safetensors\nloras | https://example.com/lora.safetensors"
        case .downloaderCredentialsTitle: return "Khóa API & Token (tùy chọn)"
        case .downloaderCivitaiKeyLabel: return "CivitAI API Key (tùy chọn)"
        case .downloaderCivitaiKeyPlaceholder: return "Nhập CivitAI API Key..."
        case .downloaderHfTokenLabel: return "HuggingFace Token (tùy chọn)"
        case .downloaderHfTokenPlaceholder: return "Nhập HuggingFace Token (hf_...)..."
        case .downloaderSkipExisting: return "Bỏ qua nếu tệp đã tồn tại"
        case .downloaderStartButton: return "Bắt đầu tải lên Drive"
        case .downloaderCancelDownloadButton: return "Hủy tải"
        case .downloaderCloseButton: return "Đóng"
        case .downloaderTokenRedactedNote: return "API key và token được truyền an toàn và luôn được ẩn khỏi nhật ký."
        case .downloaderDownloadingStatus: return "Đang tải mô hình vào Google Drive..."
        case .downloaderSuccessStatus: return "Tải mô hình hoàn tất!"
        case .downloaderValidationInvalidUrl: return "Vui lòng nhập URL http:// hoặc https:// hợp lệ."
        case .downloaderValidationInvalidFilename: return "Tên tệp không được chứa `/`, `\\`, xuống dòng hoặc `.` / `..`."
        case .downloaderValidationInvalidFolder: return "Vui lòng nhập tên thư mục đích hợp lệ."
        case .downloaderValidationEmptyBatch: return "Vui lòng nhập ít nhất một dòng chứa URL http:// hoặc https:// hợp lệ."
        case .downloaderSessionNotReadyNote: return "Cần phiên Colab ở trạng thái Sẵn sàng để bắt đầu tải."

        case .logConsoleTitle: return "Nhật ký hệ thống"
        case .logConsoleClear: return "Xóa nhật ký"
        case .logConsoleCopy: return "Sao chép"
        case .logConsoleCopied: return "Đã sao chép"
        case .logConsoleEmpty: return "Chưa có dòng nhật ký nào."
        case .logConsoleSearchPlaceholder: return "Tìm kiếm nhật ký..."
        case .logConsoleAutoScroll: return "Tự cuộn"
        case .logConsoleShow: return "Hiện nhật ký"
        case .logConsoleHide: return "Thu gọn nhật ký"
        case .logConsoleLevelAll: return "Tất cả"
        case .logConsoleLevelStages: return "Giai đoạn"
        case .logConsoleLevelErrors: return "Lỗi"

        case .errorCliMissing: return "Chưa tìm thấy công cụ `colab` trên máy Mac. Hãy bấm cài đặt tự động trước khi khởi chạy."
        case .errorSshKeyGenerationFailed: return "Không thể tạo hoặc đọc khóa SSH Ed25519"
        case .errorColabAuthFailed: return "Xác thực tài khoản Google Colab thất bại"
        case .errorDriveMountTimeout: return "Quá thời hạn 120 giây cấp quyền gắn kết Google Drive"
        case .errorGpuUnavailable: return "Google Colab hiện hết dung lượng cho GPU đã chọn. Hãy thử chọn T4/L4 hoặc thử lại sau"
        case .errorFreeTierRestricted: return "Tài khoản chưa hỗ trợ kết nối SSH từ xa (cần Colab Pro, Pro+ hoặc Compute Units)"
        case .errorSshConcurrencyLimit429: return "Phát hiện kết nối SSH trùng lặp (HTTP 429). Đang dọn phiên cũ trước khi thử lại"
        case .errorLocalPortBusy: return "Không tìm thấy cổng TCP cục bộ trống trong dải cấu hình"
        case .errorBootstrapFailed: return "Quá trình chuẩn bị ComfyUI trên máy chủ Colab gặp lỗi"
        case .errorUnknown: return "Đã xảy ra lỗi không xác định"

        case .navAccount: return "Tài khoản & Môi trường"

        case .accountSectionTitle: return "Tài khoản Google Colab"
        case .accountSectionSubtitle: return "Xác thực trước với colab-cli để khởi chạy và dừng GPU mượt mà."
        case .accountSignedInBadge: return "Đã kết nối"
        case .accountSignedOutBadge: return "Chưa đăng nhập"
        case .accountCheckingBadge: return "Đang kiểm tra..."
        case .accountSignInButton: return "Đăng nhập Google Colab"
        case .accountSignOutButton: return "Đăng xuất"
        case .accountRefreshButton: return "Kiểm tra lại"
        case .accountEmailLabel: return "Email tài khoản"
        case .accountProviderLabel: return "Phương thức"
        case .accountExpiryLabel: return "Thời hạn phiên token"
        case .accountUsageLabel: return "Hạn mức Compute"
        case .accountNotSignedInHint: return "Chưa phát hiện token Google Colab trong Keychain macOS. Hãy đăng nhập trước khi khởi chạy GPU."
        case .accountCancelSignInButton: return "Hủy đăng nhập"
        case .accountSignInCardNote: return "Đăng nhập sẽ mở trang xác thực Google và lưu token an toàn vào macOS Keychain."
        case .accountSessionsCardTitle: return "Phiên Colab đang hoạt động"
        case .accountSessionsEmptyHint: return "Không phát hiện phiên GPU từ xa nào đang chạy."

        case .quitStopFailedTitle: return "Không thể dừng phiên GPU từ xa"
        case .quitStopFailedMessage: return "Yêu cầu tắt GPU Colab không thành công (thường do chưa đăng nhập Google Colab hoặc mất kết nối). Bạn muốn thoát ứng dụng ngay bây giờ không?"
        case .quitForceExitNowButton: return "Thoát ngay (Bỏ qua)"
        case .quitReturnToAppButton: return "Quay lại ứng dụng"

        case .authStep1: return "Mở đường dẫn Google bên dưới trên trình duyệt và chọn tài khoản Colab."
        case .authStep2: return "Sao chép mã xác thực OAuth do Google cung cấp."
        case .authStep3: return "Dán mã vào ô bên dưới rồi nhấn Xác nhận mã."
        case .authSubmittingButton: return "Đang xác nhận..."

        case .telemetryComputeUnitsLabel: return "Điểm Compute Units"
        case .telemetryBurnRateLabel: return "Tốc độ tiêu thụ"
        case .telemetryEstRemainingLabel: return "Ước tính còn"
        case .telemetryAssignmentsLabel: return "Phiên đang chạy"
        case .telemetryRefreshUsageButton: return "Làm mới điểm"
        case .telemetryUsageUnavailable: return "Chưa có dữ liệu Compute Units"

        case .accountSavedListTitle: return "Tài khoản đã lưu"
        case .accountSavedListSubtitle: return "Lưu an toàn trong macOS Keychain để chuyển đổi nhanh giữa nhiều tài khoản Colab."
        case .accountSavedEmptyHint: return "Chưa có tài khoản nào được lưu. Sau khi đăng nhập thành công, tài khoản sẽ tự lưu tại đây."
        case .accountAddAnotherButton: return "Thêm tài khoản khác"
        case .accountSwitchButton: return "Chuyển đổi"
        case .accountActiveBadge: return "Đang dùng"
        case .accountRemoveButton: return "Gỡ bỏ"
        case .accountSwitchBlockedBySession: return "Hãy dừng phiên GPU đang hoạt động trước khi chuyển hoặc thêm tài khoản Colab khác."
        case .accountSwitchExpiredHint: return "Token đã lưu của tài khoản này đã hết hạn hoặc bị thu hồi. Hãy bấm Đăng nhập để cấp lại quyền."
        case .accountSwitchingStatus: return "Đang chuyển đổi tài khoản..."
        case .accountQuickSwitchTitle: return "Chuyển nhanh tài khoản"

        case .updateMenuButton: return "Kiểm tra cập nhật..."
        case .updateSheetTitle: return "Cập nhật ComfyColab"
        case .updateCurrentVersionLabel: return "Phiên bản hiện tại"
        case .updateLatestVersionLabel: return "Phiên bản mới nhất"
        case .updateCheckingStatus: return "Đang kiểm tra bản phát hành mới trên GitHub..."
        case .updateUpToDateStatus: return "Bạn đang sử dụng phiên bản mới nhất."
        case .updateAvailableStatus: return "Đã có phiên bản ComfyColab mới trên GitHub!"
        case .updateDownloadingStatus: return "Đang tải tệp cài đặt (.dmg) và kiểm tra SHA-256..."
        case .updateInstallingStatus: return "Đang xác minh chữ ký và cài đặt bản cập nhật..."
        case .updateCheckButton: return "Kiểm tra cập nhật"
        case .updateInstallAndRelaunchButton: return "Cập nhật & Khởi động lại"
        case .updateOpenReleasePageButton: return "Xem trên GitHub"
        case .updateDownloadDMGManuallyButton: return "Mở trang tải .dmg"
        case .updateReleaseNotesTitle: return "Nội dung phiên bản mới"
        case .updateBlockedByActiveSession: return "Hãy dừng phiên GPU đang hoạt động trước khi cài đặt bản cập nhật và khởi động lại."
        case .updateAutoCheckToggle: return "Tự động kiểm tra bản cập nhật khi mở ứng dụng"
        case .updateSectionTitle: return "Cập nhật phần mềm"
        case .updateBadgeShort: return "Có bản mới"
        case .updateErrorNetwork: return "Không thể kết nối GitHub Releases để kiểm tra cập nhật."
        case .updateErrorRateLimited: return "GitHub API tạm giới hạn tần suất truy vấn (HTTP 403/429). Vui lòng thử lại sau ít phút."
        case .updateErrorChecksumMismatch: return "Mã kiểm tra SHA-256 của tệp tải về không khớp. Đã hủy cài đặt để đảm bảo an toàn."
        case .updateErrorNoDMGAsset: return "Bản phát hành trên GitHub chưa đính kèm tệp cài đặt .dmg hợp lệ."
        case .updateErrorInstallFailed: return "Không thể thay thế tệp ứng dụng tự động."
        case .updateOpenedDMGHint: return "Đã tải và mở tệp .dmg đã kiểm chứng SHA-256. Kéo ComfyColab vào thư mục Applications để hoàn tất cập nhật."

        case .settingsInstallComfyReel: return "Cài đặt ComfyReel (Studio Dựng Phim AI)"
        case .settingsInstallComfyReelNote: return "Tắt mặc định để tối ưu khởi động nhanh. Khi bật, DB SQLite chạy trên NVMe /tmp và sao lưu an toàn sang Google Drive."
        case .workspaceModeComfyUI: return "ComfyUI"
        case .workspaceModeComfyReel: return "ComfyReel"
        case .workspaceModeSplit: return "Chia đôi"
        case .workspacePopOutComfyReel: return "Tách ComfyReel"
        case .workspaceComfyReelDisabledHint: return "ComfyReel đang tắt trong Cài đặt. Hãy bật ComfyReel và khởi động lại phiên GPU để cài đặt Studio."
        case .comfyReelPopoutWindowTitle: return "ComfyReel Studio"
        case .comfyReelPopoutEmptyTitle: return "Chưa có phiên Colab sẵn sàng"
        case .comfyReelPopoutEmptyBody: return "Hãy khởi chạy hoặc kết nối lại GPU Colab ở cửa sổ chính để mở ComfyReel."

        case .settingsTailscaleSectionTitle: return "Tailscale Hybrid & Phone VCam"
        case .settingsTailscaleEnable: return "Bật Tailscale Direct song song SSH"
        case .settingsTailscaleEnableNote: return "Giữ đường hầm SSH làm kênh điều khiển ổn định và mở thêm luồng HTTPS Tailscale Serve tốc độ cao cho Web UI & Phone VCam."
        case .settingsTailscaleHostname: return "Tên máy trên Tailnet (Hostname)"
        case .settingsTailscaleHostnameValidation: return "Tên máy chỉ gồm chữ thường a-z, số 0-9 hoặc dấu '-' (2–32 ký tự)."
        case .settingsTailscaleAuthKey: return "Tailscale Auth Key (macOS Keychain)"
        case .settingsTailscaleAuthKeyPlaceholder: return "tskey-auth-... (để trống nếu dùng Colab Secret TAILSCALE_AUTHKEY)"
        case .settingsTailscaleKeySavedBadge: return "Đã lưu trong Keychain"
        case .settingsTailscaleClearKeyButton: return "Xóa khóa"
        case .settingsTailscaleAuthKeyNote: return "Khóa được mã hóa an toàn trong macOS Keychain, không lưu vào UserDefaults và tự che khỏi nhật ký."
        case .settingsPreferTailscaleURL: return "Ưu tiên dùng Tailscale Direct trong Workspace & Trình duyệt"
        case .workspaceRouteSSH: return "SSH"
        case .workspaceRouteTailscale: return "Tailscale"
        case .workspaceRouteTooltip: return "Chuyển nhanh giữa SSH Tunnel cục bộ và Tailscale Direct"
        case .phoneVCamButton: return "Phone VCam QR"
        case .phoneVCamSheetTitle: return "Kết nối Phone VCam qua Tailscale"
        case .phoneVCamSheetSubtitle: return "Quét mã QR bằng điện thoại cùng mạng Tailnet để stream camera hoặc mở studio trực tiếp tới GPU Colab."
        case .phoneVCamTargetLabel: return "Đích mở"
        case .phoneVCamTargetComfyReel: return "ComfyReel VCam (/comfyreel/)"
        case .phoneVCamTargetComfyUI: return "ComfyUI (/)"
        case .phoneVCamHttpsBadge: return "HTTPS Secure Context sẵn sàng (hỗ trợ Camera API trên điện thoại)"
        case .phoneVCamHttpWarning: return "Đang dùng HTTP không mã hóa — trình duyệt di động thường yêu cầu HTTPS Serve trên Tailnet để cấp quyền Camera."
        case .phoneVCamCopyURLButton: return "Sao chép URL"
        case .phoneVCamCopiedToast: return "Đã sao chép"
        case .phoneVCamOpenBrowserButton: return "Mở trên Mac"
        case .phoneVCamSetupGuide: return "1. Cài app Tailscale trên iPhone/Android và đăng nhập cùng Tailnet.\n2. Bật MagicDNS + HTTPS trong mục DNS của Tailscale Admin, sau đó quét mã QR trên."

        case .stopAllSessionsButton: return "Ngắt & xóa tất cả phiên"
        case .stopAllSessionsConfirmTitle: return "Ngắt & xóa toàn bộ phiên Google Colab?"
        case .stopAllSessionsConfirmBody: return "Thao tác này sẽ đóng đường hầm SSH cục bộ, dừng mọi runtime đang chạy (kể cả phiên ẩn [?]) và thu hồi tài nguyên GPU để ngừng tiêu tốn Compute Units."
        case .stopAllSessionsConfirmAction: return "Ngắt & xóa ngay"
        case .verifySessionsStoppedButton: return "Xác nhận 0 phiên"
        case .orphanedSessionBadge: return "[?] Ẩn trên Colab"
        case .orphanedSessionTitle: return "Phiên chạy trên máy chủ Colab (ngoài sessions.json)"
        case .stopVerificationClearTitle: return "Đã xác nhận: 0 phiên Colab đang chạy"
        case .stopVerificationClearDetail: return "Không còn máy ảo hay GPU nào giữ Compute Units trên tài khoản."
        case .stopVerificationRemainingTitle: return "Vẫn còn phiên hoặc phân bổ đang chạy"
        case .stopVerificationRemainingHint: return "Hãy bấm 'Ngắt & xóa tất cả phiên' lần nữa hoặc kiểm tra trực tiếp trong Google Colab > Manage sessions."
        case .stopVerificationUnverifiedTitle: return "Chưa xác minh được danh sách phiên Colab"
        case .unlistedAssignmentsWarning: return "Phát hiện tài nguyên đang được phân bổ trên tài khoản nhưng chưa liệt kê trong colab sessions. Bấm 'Ngắt & xóa tất cả phiên' để dọn sạch hoặc kiểm tra Google Colab."

        case .settingsTailscaleSavedButDisabledHint: return "Đã lưu Auth Key trong Keychain nhưng công tắc 'Bật Tailscale Direct' phía trên đang tắt — hãy bật công tắc và khởi động/nối lại phiên để kích hoạt link https://*.ts.net."
        case .workspaceHideToolbarButton: return "Thu gọn thanh điều hướng Web"
        case .workspaceShowToolbarButton: return "Hiện thanh điều hướng Web"
        case .toolbarModelsShort: return "Tải Model"

        case .bootProfileLabel: return "Hồ sơ khởi động"
        case .bootProfileFast: return "Siêu tốc"
        case .bootProfileBalanced: return "Cân bằng"
        case .bootProfileFull: return "Đầy đủ"
        case .bootProfileCustom: return "Tùy chỉnh"
        case .vramPresetLabel: return "Tối ưu VRAM"
        case .vramPresetAuto: return "Tự động"
        case .vramPresetLow: return "Low VRAM"
        case .vramPresetNormal: return "Normal"
        case .vramPresetHigh: return "High + BF16"
        case .vramPresetManual: return "Thủ công"
        case .sageAttentionToggle: return "Bật SageAttention (GPU L4/A100/H100)"
        case .sageAttentionUnsupportedHint: return "T4 (Turing) không hỗ trợ binary SageAttention; hệ thống tự bỏ qua."
        case .optimizationAdvisorTitle: return "Gợi ý tối ưu thông minh"
        case .storageHealthLabel: return "Lưu trữ Drive & NVMe"
        case .storageCleanupButton: return "Dọn rác"
        case .storageCleanupConfirmTitle: return "Xác nhận dọn tệp rác & cache?"
        case .storageCleanupConfirmAction: return "Dọn ngay"
        case .storageCleanupDoneStatus: return "Đã dọn rác thành công"
        case .bootTotalDurationLabel: return "Tổng thời gian boot"

        case .driveExplorerTitle: return "Trình quản lý thư mục Google Drive"
        case .driveDisconnectedTitle: return "Chưa kết nối tới Google Drive"
        case .driveDisconnectedBody: return "Khởi chạy GPU Colab hoặc nối lại phiên đang hoạt động để duyệt tệp, tải lên dataset và chỉnh sửa caption trực tiếp."
        case .driveUploadFilesButton: return "Tải tệp lên"
        case .driveUploadFolderButton: return "Tải thư mục"
        case .driveNewFolderButton: return "Thư mục mới"
        case .driveRefreshButton: return "Làm mới"
        case .driveSearchPlaceholder: return "Lọc theo tên..."
        case .driveDownloadButton: return "Tải về Mac"
        case .driveRenameButton: return "Đổi tên"
        case .driveDeleteButton: return "Xóa"
        case .driveCopyPathButton: return "Chép đường dẫn Colab"
        case .driveSaveTextButton: return "Lưu thay đổi"
        case .driveProtectedBadge: return "Hệ thống"
        case .driveUseAsDatasetButton: return "Chọn làm Dataset LoRA"
        case .driveEmptyFolderHint: return "Thư mục trống. Kéo thả tệp hoặc thư mục dataset từ Finder vào đây để tải lên."
        case .driveNewFolderTitle: return "Tạo thư mục mới"
        case .driveNewFileButton: return "Tệp mới"
        case .driveNewFileTitle: return "Tạo tệp văn bản / caption / config mới"
        case .driveMoveButton: return "Di chuyển"
        case .driveMoveTitle: return "Di chuyển tới thư mục đích (tương đối)"
        case .driveCreateCaptionButton: return "Caption .txt"
        case .driveSelectModeButton: return "Chọn nhiều"
        case .driveBatchDeleteButton: return "Xóa đã chọn"
        case .driveDrawerToggleButton: return "Cây Drive"
        case .driveRenameTitle: return "Đổi tên mục đã chọn"
        case .driveDeleteConfirmTitle: return "Xóa mục này trên Google Drive?"

        case .sessionModeLabel: return "Chế độ phiên (chọn trước khi nối GPU)"
        case .sessionModeComfyTitle: return "ComfyUI Studio"
        case .sessionModeComfySubtitle: return "Tạo ảnh/video, Workflows, Pixaroma & ComfyReel"
        case .sessionModeTrainingTitle: return "LoRA Training Studio"
        case .sessionModeTrainingSubtitle: return "Dành 100% VRAM cho train LoRA (AI-Toolkit + Kohya_ss)"
        case .startTrainingButton: return "Khởi chạy GPU & Train LoRA"
        case .trainingModelFamilyLabel: return "Dòng model muốn train"
        case .trainingModalityImage: return "Ảnh (Image Models)"
        case .trainingModalityVideo: return "Video & Audio-Video"
        case .trainingModalityMusic: return "Nhạc & Bài hát (Music / Song)"
        case .trainingObjectiveLabel: return "Mục tiêu & Yêu cầu train"
        case .trainingTriggerWordLabel: return "Từ khóa kích hoạt (Trigger)"
        case .trainingTriggerWordPlaceholder: return "vd: sks_person, real_skin, my_voice..."
        case .trainingPresetPreviewLabel: return "Preset tối ưu tự động"
        case .trainingEngineLabel: return "Engine Training"
        case .trainingEngineRecommendedBadge: return "Khuyên dùng"
        case .trainingDatasetPathLabel: return "Thư mục Dataset"
        case .trainingAutoStopToggle: return "Training Guard: Tự dừng GPU sau khi train & xuất LoRA xong"
        case .trainingPersistHFCacheToggle: return "Lưu HF model cache trên Google Drive (tránh tải lại)"
        case .trainingGuardBannerTitle: return "Train LoRA hoàn tất — GPU sẽ tự dừng sau"
        case .trainingCancelAutoStopButton: return "Hủy tự dừng"
        case .trainingStatusLabel: return "Trạng thái Train LoRA"
        case .trainingStatusIdle: return "Đang chờ job"
        case .trainingStatusRunning: return "Đang train"
        case .trainingStatusSyncing: return "Đang đồng bộ Drive"
        case .trainingStatusCompleted: return "Hoàn tất"
        case .trainingExportedLoraLabel: return "LoRA đã xuất"
        case .trainingStudioTitle: return "LoRA Training Studio"
        case .trainingStudioSetupGpu: return "GPU sẵn sàng"
        case .trainingStudioSetupDrive: return "Drive đã kết nối"
        case .trainingStudioSetupFolders: return "%d mới · %d đã có"
        case .trainingStudioSetupEnv: return "Môi trường train"
        case .trainingStudioSetupDatasets: return "Dataset"
        case .trainingStudioModeAuto: return "Tự động"
        case .trainingStudioModeManual: return "Thủ công"
        case .trainingStudioTrainWithTemplate: return "Train theo template"
        case .trainingStudioConfirmAndTrain: return "Xác nhận & Train"
        case .trainingStudioIdleTimer: return "Chờ cấu hình"
        case .trainingStudioEmptyDataset: return "Thư mục này chưa có ảnh — hãy tải ảnh (.png/.jpg/.webp) + caption .txt lên Drive trước."
        case .trainingStudioRunNameLabel: return "Tên run (run_name)"
        case .trainingStudioLaunching: return "Đang khởi chạy trainer..."
        case .trainingStudioRunning: return "Trainer đang chạy"
        case .trainingStudioPreparing: return "Đang cấp phát GPU, kết nối Drive và chuẩn bị thư mục train..."
        case .trainingStudioRankLabel: return "Rank (dim)"
        case .trainingStudioAlphaLabel: return "Alpha"
        case .trainingStudioLearningRateLabel: return "Learning rate"
        case .trainingStudioStepsLabel: return "Số steps"
        case .trainingStudioResolutionLabel: return "Độ phân giải / Frames"
        case .trainingStudioGraceLabel: return "Chờ sau khi xong (phút)"
        case .trainingStudioFreeGPUButton: return "Free GPU"
        case .trainingStudioNewFolderButton: return "Tạo thư mục"
        case .trainingStudioImagesCaptions: return "%d ảnh · %d caption"
        case .trainingStudioDatasetsFound: return "%d dataset"
        case .trainingStudioDatasetLabel: return "Dataset"
        case .trainingStudioProgressTitle: return "Tiến độ train"
        case .trainingStudioCompletedTitle: return "Train xong — LoRA đã xuất"
        case .trainingStudioFailedTitle: return "Train thất bại"
        case .trainingStudioRefreshButton: return "Quét lại"
        case .trainingStudioInvalidForm: return "Kiểm tra lại tên run, số steps và rank/alpha/LR trước khi train."
        case .trainingTemplateFluxTitle: return "FLUX · Character"
        case .trainingTemplateFluxSubtitle: return "Nhân vật/OC đồng nhất, ưu tiên khuôn mặt và trang phục."
        case .trainingTemplateKreaTitle: return "Krea2 · Realistic Skin"
        case .trainingTemplateKreaSubtitle: return "Da thật, micro-detail, LR thấp và timestep weighting."
        case .trainingCaptionTitle: return "Auto caption ảnh dataset"
        case .trainingCaptionSubtitle: return "Florence-2 mô tả ảnh bằng GPU rồi ghi <tên_ảnh>.txt cạnh ảnh trên Drive (có thể ghép trigger word). Chế độ chỉ trigger không cần tải model."
        case .trainingCaptionModelLabel: return "Model caption"
        case .trainingCaptionStartButton: return "Tạo caption"
        case .trainingCaptionOverwriteToggle: return "Ghi đè .txt đã có"
        case .trainingCaptionProgressFormat: return "%d/%d ảnh · %@"
        case .trainingCaptionDoneFormat: return "Đã tạo xong %d caption."
        case .trainingCaptionNonePending: return "Tất cả ảnh đã có caption .txt."
        case .trainingCaptionTriggerHint: return "Chế độ chỉ trigger cần nhập trigger word (vd: sks_person)."
        case .trainingCaptionNoTunnelError: return "Chưa có đường hầm SSH để tạo caption."
        case .highMemUnsupportedHint: return "GPU này dùng cấu hình RAM cố định trên Colab — tự động bỏ cờ --high-mem để tránh lỗi từ chối cấp phát."
        case .gpuUnavailableRecoveryHint: return "L4/A100/H100 qua Colab CLI hay lỗi 503/412 do hết pool hoặc còn phiên cũ treo. Hãy dọn phiên tồn đọng hoặc hạ bậc GPU:"
        case .gpuCleanAndRetryButton: return "Dọn phiên cũ & thử lại"
        case .gpuFallbackButtonFormat: return "Hạ sang %@"
        }
    }

    private static func enText(_ key: AppStringKey) -> String {
        switch key {
        case .appName: return "ComfyColab"
        case .appSubtitle: return "Google Colab GPU Orchestrator for ComfyUI"
        case .paidColabDisclosure: return "Requires a paid Google Colab tier (Colab Pro, Pro+, or Pay-as-you-go Compute Units) for remote SSH access."

        case .statusIdle: return "Ready to launch"
        case .statusPreFlight: return "Checking local environment..."
        case .statusWaitingForColabAuth: return "Waiting for Colab authentication"
        case .statusProvisioning: return "Provisioning Colab GPU runtime..."
        case .statusWaitingForDriveAuth: return "Waiting for Google Drive permission"
        case .statusBootstrapping: return "Bootstrapping ComfyUI on GPU..."
        case .statusReady: return "ComfyUI is ready"
        case .statusReconnecting: return "Reconnecting SSH tunnel..."
        case .statusStopping: return "Stopping GPU runtime..."
        case .statusError: return "Error occurred"

        case .stageRepoSync: return "Syncing ComfyUIonColab repository..."
        case .stageDriveCheck: return "Checking MyDrive/ComfyUI_Data storage..."
        case .stageComfyCore: return "Installing ComfyUI core and dependencies..."
        case .stageTrainingEnv: return "Setting up isolated LoRA Training environment..."
        case .stageSymlinks: return "Linking models, input, output, and workflows..."
        case .stagePatches: return "Applying compatibility and performance patches..."
        case .stageTrainingSync: return "Preparing datasets, presets, and checkpoint sync..."
        case .stageCustomNodes: return "Restoring and updating Custom Nodes..."
        case .stageLaunching: return "Starting ComfyUI server on GPU..."
        case .stageReady: return "ComfyUI server is ready"

        case .navOverview: return "Session Overview"
        case .navWorkspace: return "ComfyUI Workspace"
        case .navDrive: return "Drive Explorer"
        case .navLogs: return "System Logs"

        case .preFlightTitle: return "macOS Environment Check"
        case .preFlightColabCLI: return "google-colab-cli (colab)"
        case .preFlightSSHKey: return "Ed25519 SSH Key (~/.ssh/id_ed25519)"
        case .preFlightCLISettings: return "colab-cli settings (auto-update check disabled)"
        case .preFlightReady: return "Environment ready"
        case .preFlightMissingAction: return "Install & Fix Automatically"
        case .preFlightInstalling: return "Installing missing prerequisites..."
        case .preFlightRefreshAction: return "Re-check"
        case .preFlightUvMissingHint: return "Requires `uv` (Homebrew: `brew install uv`) for 1-click `colab` installation."
        case .preFlightInstallCLIShort: return "Install colab"
        case .preFlightGenerateSSHKey: return "Generate SSH Key"
        case .preFlightApplyCLISettings: return "Update Config"

        case .gpuSectionTitle: return "GPU Hardware Configuration"
        case .gpuTypeLabel: return "GPU Type"
        case .highMemToggle: return "High-RAM Runtime"
        case .startGPUButton: return "Start GPU & ComfyUI"
        case .stopGPUButton: return "Stop GPU"
        case .forceStopButton: return "Force Stop"
        case .retryButton: return "Retry"
        case .openComfyUIButton: return "Open ComfyUI"
        case .openExternalBrowserButton: return "Open in External Browser"
        case .reattachBannerTitle: return "Active Colab session detected"
        case .reattachBannerSubtitle: return "Re-attach directly without provisioning a duplicate GPU runtime."
        case .reattachButton: return "Re-attach Session"
        case .reattachCheckButton: return "Check Sessions"
        case .stopExistingSessionButton: return "Stop Existing Session"
        case .sessionHardwareLabel: return "Hardware"
        case .openModeLabel: return "Open Mode"
        case .idleWatchdogLabel: return "Idle Auto-Stop"
        case .idleWatchdogDisabled: return "Off"
        case .minutesUnit: return "min"
        case .progressStepsTitle: return "Session Progress"
        case .stepEnvCheck: return "Pre-Flight"
        case .stepProvisioning: return "Provision GPU"
        case .stepDriveMount: return "Mount Drive"
        case .stepComfyBootstrap: return "Launch ComfyUI"
        case .workspaceTitle: return "Embedded ComfyUI Workspace"
        case .workspaceWaitingSubtitle: return "Launch a GPU runtime and finish bootstrapping to use ComfyUI directly inside the app."
        case .workspaceExternalModeTitle: return "External Browser Mode Active"
        case .workspaceExternalModeSubtitle: return "ComfyUI is set to open in your default browser. Open it now or switch to the embedded workspace."
        case .workspaceSwitchToEmbeddedButton: return "Switch to Embedded View"
        case .localEndpointLabel: return "Local Endpoint"
        case .sessionNameLabel: return "Session"
        case .activeSessionNotice: return "Active"
        case .reconnectBannerText: return "Reconnecting SSH tunnel — remote GPU render jobs remain intact."

        case .colabAuthTitle: return "Authenticate Google Colab"
        case .colabAuthInstruction: return "Sign in with Google in the opened browser tab, then paste the authorization code below:"
        case .colabAuthCodePlaceholder: return "Paste OAuth authorization code here..."
        case .colabAuthOpenBrowser: return "Re-open Auth Page"
        case .colabAuthSubmit: return "Submit Code"
        case .colabAuthPasteButton: return "Paste from Clipboard"
        case .driveAuthTitle: return "Authorize Google Drive Mount"
        case .driveAuthPressEnterInstruction: return "Approve Google Drive access in the opened browser tab, then click Continue below."
        case .driveAuthPasteCodeInstruction: return "Copy the Google Drive authorization code from your browser and paste it below:"
        case .driveAuthCodePlaceholder: return "Paste Google Drive authorization code..."
        case .driveAuthConfirmButton: return "Continue"
        case .driveAuthCountdownLabel: return "Time remaining"
        case .authNoURLHint: return "Check the opened browser tab or inspect the live logs."
        case .authTimeoutWarning: return "Wait aborts cleanly after 120s to avoid hanging."
        case .cancelButton: return "Cancel"

        case .telemetryTitle: return "GPU Resource Telemetry"
        case .telemetryGPULabel: return "GPU"
        case .telemetryVRAMLabel: return "VRAM"
        case .telemetryRAMLabel: return "RAM"
        case .telemetryQueueLabel: return "Queue"
        case .telemetryIdleLabel: return "Idle Time"
        case .telemetryUptimeLabel: return "Uptime"
        case .telemetryQueueRunning: return "running"
        case .telemetryQueuePending: return "pending"
        case .telemetryQueueIdle: return "Idle"
        case .telemetryPausedBadge: return "Paused"
        case .telemetryWaitingData: return "Waiting for ComfyUI telemetry..."
        case .menuBarOpenDashboardButton: return "Open Dashboard"
        case .menuBarSettingsButton: return "Settings..."
        case .menuBarQuitButton: return "Quit ComfyColab"

        case .idleWarningNotificationTitle: return "GPU Auto-Stop Warning"
        case .idleWarningNotificationBody: return "ComfyUI has been idle and will stop the Colab GPU in 2 minutes to save Compute Units."
        case .idleAutoStopNotificationTitle: return "GPU Stopped Automatically"
        case .idleAutoStopNotificationBody: return "The Colab GPU runtime was stopped after reaching the configured idle timeout."
        case .quitConfirmTitle: return "Colab GPU Session Still Active"
        case .quitConfirmMessage: return "Quitting without stopping the GPU will keep consuming Compute Units. How would you like to proceed?"
        case .quitStopAndExitButton: return "Stop GPU & Quit"
        case .quitKeepRunningAndExitButton: return "Keep GPU Running & Quit"
        case .quitCancelButton: return "Cancel"
        case .sleepWarningNotificationTitle: return "Mac Entering Sleep While GPU Is Active"
        case .sleepWarningNotificationBody: return "ComfyUI continues running on Colab; ComfyColab will automatically reconnect SSH on wake."

        case .settingsTitle: return "ComfyColab Settings"
        case .settingsColabSectionTitle: return "Session & Google Colab"
        case .settingsSyncSectionTitle: return "Sync & ComfyUI Bootstrap"
        case .settingsAppSectionTitle: return "App & Compute Safety"
        case .settingsSessionName: return "Colab Session Name"
        case .settingsDriveDataPath: return "Google Drive Data Path"
        case .settingsPreferredLocalPort: return "Preferred Local Port"
        case .settingsExtraArgs: return "Extra ComfyUI CLI Arguments"
        case .settingsExtraArgsPlaceholder: return "Default: --preview-method auto --enable-cors-header"
        case .settingsIdleStopMinutes: return "Idle Auto-Stop (minutes, 0 to disable)"
        case .settingsUpdateNodes: return "Auto-update Custom Nodes"
        case .settingsInstallVideoNodes: return "Install Default Video Nodes"
        case .settingsUseDriveBackup: return "Use Custom Nodes Backup (.tar.zst)"
        case .settingsOutputToInputSync: return "Live Output-to-Input Sync"
        case .settingsOpenMode: return "ComfyUI Open Mode"
        case .settingsOpenModeExternal: return "Default External Browser"
        case .settingsOpenModeEmbedded: return "Embedded App Window"
        case .settingsLanguage: return "Interface Language"
        case .settingsSaveButton: return "Save Settings"
        case .settingsResetButton: return "Reset to Defaults"
        case .settingsSavedToast: return "Settings saved"
        case .settingsValidationInvalidSession: return "Session name must be 2–32 lowercase alphanumeric/hyphen characters."
        case .settingsValidationInvalidDrivePath: return "Drive path must start with `/` and contain no newlines."
        case .settingsValidationInvalidPort: return "Local port must be between 1024 and 65535."
        case .settingsValidationInvalidIdle: return "Idle timeout must be 0 (off) or between 5 and 240 minutes."

        case .webViewReload: return "Reload"
        case .webViewBack: return "Back"
        case .webViewForward: return "Forward"
        case .webViewResetZoom: return "Reset Zoom (100%)"
        case .webViewDownloading: return "Downloading"
        case .webViewDownloadSavedTitle: return "Download Saved"
        case .webViewDownloadSavedBody: return "File saved safely to your Downloads folder."
        case .webViewDownloadFailed: return "Download failed"
        case .webViewRevealInFinder: return "Show in Finder"
        case .webViewJSAlertTitle: return "ComfyUI Notice"
        case .webViewJSConfirmTitle: return "Confirm Action"
        case .webViewJSPromptTitle: return "Input Required"
        case .webViewOK: return "OK"

        case .downloaderTitle: return "Download AI Models to Google Drive"
        case .downloaderSubtitle: return "Stream directly into MyDrive/ComfyUI_Data/models over the active SSH tunnel."
        case .downloaderButton: return "Download Models"
        case .downloaderModeLabel: return "Download Mode"
        case .downloaderModeSingle: return "Single URL"
        case .downloaderModeBatch: return "Batch List"
        case .downloaderUrlLabel: return "Model Download URL"
        case .downloaderUrlPlaceholder: return "https://civitai.com/api/download/models/... or https://huggingface.co/..."
        case .downloaderFolderLabel: return "Target Folder Category"
        case .downloaderCustomFolderOption: return "Custom folder..."
        case .downloaderCustomFolderLabel: return "Custom Folder Name"
        case .downloaderCustomFolderPlaceholder: return "e.g., diffusion_models or custom_models"
        case .downloaderCustomFilenameLabel: return "Custom Filename (optional)"
        case .downloaderCustomFilenamePlaceholder: return "Leave empty to auto-detect from URL"
        case .downloaderBatchHelp: return "One entry per line as `folder | url | filename` (or `[folder]` headers with `url | filename`)."
        case .downloaderBatchPlaceholder: return "checkpoints | https://example.com/model.safetensors | custom_name.safetensors\nloras | https://example.com/lora.safetensors"
        case .downloaderCredentialsTitle: return "API Keys & Tokens (optional)"
        case .downloaderCivitaiKeyLabel: return "CivitAI API Key (optional)"
        case .downloaderCivitaiKeyPlaceholder: return "Enter CivitAI API Key..."
        case .downloaderHfTokenLabel: return "HuggingFace Token (optional)"
        case .downloaderHfTokenPlaceholder: return "Enter HuggingFace Token (hf_...)..."
        case .downloaderSkipExisting: return "Skip if file already exists"
        case .downloaderStartButton: return "Start Download to Drive"
        case .downloaderCancelDownloadButton: return "Cancel Download"
        case .downloaderCloseButton: return "Close"
        case .downloaderTokenRedactedNote: return "API keys and tokens are transmitted securely and redacted from all logs."
        case .downloaderDownloadingStatus: return "Downloading model into Google Drive..."
        case .downloaderSuccessStatus: return "Model download completed!"
        case .downloaderValidationInvalidUrl: return "Please enter a valid http:// or https:// URL."
        case .downloaderValidationInvalidFilename: return "Filename must not contain `/`, `\\`, newlines, or `.` / `..`."
        case .downloaderValidationInvalidFolder: return "Please enter a valid target folder name."
        case .downloaderValidationEmptyBatch: return "Please enter at least one line with a valid http:// or https:// URL."
        case .downloaderSessionNotReadyNote: return "Colab session must be Ready to start downloading."

        case .logConsoleTitle: return "Live System Logs"
        case .logConsoleClear: return "Clear Logs"
        case .logConsoleCopy: return "Copy"
        case .logConsoleCopied: return "Copied"
        case .logConsoleEmpty: return "No log entries yet."
        case .logConsoleSearchPlaceholder: return "Filter logs..."
        case .logConsoleAutoScroll: return "Auto-scroll"
        case .logConsoleShow: return "Show Logs"
        case .logConsoleHide: return "Hide Logs"
        case .logConsoleLevelAll: return "All"
        case .logConsoleLevelStages: return "Stages"
        case .logConsoleLevelErrors: return "Errors"

        case .errorCliMissing: return "The `colab` CLI tool was not found. Use automatic setup before launching."
        case .errorSshKeyGenerationFailed: return "Failed to generate or read the Ed25519 SSH key"
        case .errorColabAuthFailed: return "Google Colab authentication failed"
        case .errorDriveMountTimeout: return "Google Drive authorization timed out after 120 seconds"
        case .errorGpuUnavailable: return "Selected GPU tier is currently unavailable on Colab. Try T4/L4 or retry later"
        case .errorFreeTierRestricted: return "Account lacks paid remote SSH access (Colab Pro, Pro+, or Compute Units required)"
        case .errorSshConcurrencyLimit429: return "Concurrent SSH session conflict (HTTP 429). Cleaning up before reconnecting"
        case .errorLocalPortBusy: return "No free local TCP port found in the configured range"
        case .errorBootstrapFailed: return "Remote ComfyUI bootstrap failed on the Colab VM"
        case .errorUnknown: return "An unexpected error occurred"

        case .navAccount: return "Account & Environment"

        case .accountSectionTitle: return "Google Colab Account"
        case .accountSectionSubtitle: return "Authenticate with colab-cli upfront so GPU launch and shutdown work reliably."
        case .accountSignedInBadge: return "Connected"
        case .accountSignedOutBadge: return "Signed Out"
        case .accountCheckingBadge: return "Checking..."
        case .accountSignInButton: return "Sign In to Google Colab"
        case .accountSignOutButton: return "Sign Out"
        case .accountRefreshButton: return "Re-check Status"
        case .accountEmailLabel: return "Account Email"
        case .accountProviderLabel: return "Auth Provider"
        case .accountExpiryLabel: return "Token Expires In"
        case .accountUsageLabel: return "Compute Usage"
        case .accountNotSignedInHint: return "No Google Colab OAuth token found in macOS Keychain. Sign in before launching a GPU runtime."
        case .accountCancelSignInButton: return "Cancel Sign-In"
        case .accountSignInCardNote: return "Sign-in opens Google OAuth in your browser and stores the token securely in macOS Keychain."
        case .accountSessionsCardTitle: return "Active Remote Sessions"
        case .accountSessionsEmptyHint: return "No active remote Colab sessions detected."

        case .quitStopFailedTitle: return "Could Not Stop Remote GPU Runtime"
        case .quitStopFailedMessage: return "Stopping the remote Colab runtime failed (often because Google Colab is signed out or unreachable). Quit ComfyColab anyway?"
        case .quitForceExitNowButton: return "Quit Anyway"
        case .quitReturnToAppButton: return "Return to App"

        case .authStep1: return "Open the Google authorization link below in your browser and choose your Colab account."
        case .authStep2: return "Copy the OAuth verification code displayed by Google."
        case .authStep3: return "Paste the code below and click Submit Code."
        case .authSubmittingButton: return "Submitting..."

        case .telemetryComputeUnitsLabel: return "Compute Units"
        case .telemetryBurnRateLabel: return "Burn Rate"
        case .telemetryEstRemainingLabel: return "Est. Remaining"
        case .telemetryAssignmentsLabel: return "Assignments"
        case .telemetryRefreshUsageButton: return "Refresh Balance"
        case .telemetryUsageUnavailable: return "Compute Units unavailable"

        case .accountSavedListTitle: return "Saved Accounts"
        case .accountSavedListSubtitle: return "Stored securely in macOS Keychain for instant swapping across multiple Colab accounts."
        case .accountSavedEmptyHint: return "No saved accounts yet. Signed-in accounts are saved here automatically."
        case .accountAddAnotherButton: return "Add Another Account"
        case .accountSwitchButton: return "Switch"
        case .accountActiveBadge: return "Active"
        case .accountRemoveButton: return "Remove"
        case .accountSwitchBlockedBySession: return "Stop the active GPU runtime before switching or adding another Colab account."
        case .accountSwitchExpiredHint: return "The saved token for this account expired or was revoked. Sign in again to re-authorize."
        case .accountSwitchingStatus: return "Switching account..."
        case .accountQuickSwitchTitle: return "Quick Account Switch"

        case .updateMenuButton: return "Check for Updates..."
        case .updateSheetTitle: return "Software Update"
        case .updateCurrentVersionLabel: return "Current Version"
        case .updateLatestVersionLabel: return "Latest Version"
        case .updateCheckingStatus: return "Checking GitHub Releases for updates..."
        case .updateUpToDateStatus: return "You are running the latest version."
        case .updateAvailableStatus: return "A newer version of ComfyColab is available on GitHub!"
        case .updateDownloadingStatus: return "Downloading installer (.dmg) and verifying SHA-256..."
        case .updateInstallingStatus: return "Verifying bundle signature and installing update..."
        case .updateCheckButton: return "Check for Updates"
        case .updateInstallAndRelaunchButton: return "Update & Relaunch"
        case .updateOpenReleasePageButton: return "View on GitHub"
        case .updateDownloadDMGManuallyButton: return "Open Download Page"
        case .updateReleaseNotesTitle: return "Release Notes"
        case .updateBlockedByActiveSession: return "Stop the active GPU session before installing the update and relaunching."
        case .updateAutoCheckToggle: return "Automatically check for updates at launch"
        case .updateSectionTitle: return "Software Updates"
        case .updateBadgeShort: return "Update"
        case .updateErrorNetwork: return "Could not reach GitHub Releases to check for updates."
        case .updateErrorRateLimited: return "GitHub API rate limit reached (HTTP 403/429). Please retry shortly."
        case .updateErrorChecksumMismatch: return "SHA-256 checksum mismatch detected on downloaded installer. Installation aborted for safety."
        case .updateErrorNoDMGAsset: return "No valid .dmg installer asset was found in the GitHub release."
        case .updateErrorInstallFailed: return "Could not replace the installed application bundle automatically."
        case .updateOpenedDMGHint: return "Downloaded and opened the SHA-256 verified .dmg installer. Drag ComfyColab to Applications to finish updating."

        case .settingsInstallComfyReel: return "Install ComfyReel (AI Video Studio)"
        case .settingsInstallComfyReelNote: return "Off by default for fast boot. When enabled, its SQLite database runs on NVMe /tmp and safely syncs back to Google Drive."
        case .workspaceModeComfyUI: return "ComfyUI"
        case .workspaceModeComfyReel: return "ComfyReel"
        case .workspaceModeSplit: return "Split"
        case .workspacePopOutComfyReel: return "Pop Out"
        case .workspaceComfyReelDisabledHint: return "ComfyReel is disabled in Settings. Enable ComfyReel and restart the GPU session to install the studio."
        case .comfyReelPopoutWindowTitle: return "ComfyReel Studio"
        case .comfyReelPopoutEmptyTitle: return "No Active Colab Session"
        case .comfyReelPopoutEmptyBody: return "Start or re-attach a Colab GPU session in the main dashboard window to open ComfyReel."

        case .settingsTailscaleSectionTitle: return "Tailscale Hybrid & Phone VCam"
        case .settingsTailscaleEnable: return "Enable Tailscale Direct alongside SSH"
        case .settingsTailscaleEnableNote: return "Keeps SSH as a reliable control channel while exposing a high-throughput Tailscale Serve HTTPS endpoint for Web UI & Phone VCam."
        case .settingsTailscaleHostname: return "Tailnet Hostname"
        case .settingsTailscaleHostnameValidation: return "Hostname must use 2–32 lowercase a-z, 0-9, or '-' characters."
        case .settingsTailscaleAuthKey: return "Tailscale Auth Key (macOS Keychain)"
        case .settingsTailscaleAuthKeyPlaceholder: return "tskey-auth-... (leave blank to use Colab Secret TAILSCALE_AUTHKEY)"
        case .settingsTailscaleKeySavedBadge: return "Saved in Keychain"
        case .settingsTailscaleClearKeyButton: return "Clear Key"
        case .settingsTailscaleAuthKeyNote: return "Stored encrypted in macOS Keychain (never UserDefaults) and redacted from logs automatically."
        case .settingsPreferTailscaleURL: return "Prefer Tailscale Direct URL in Workspace & Browser"
        case .workspaceRouteSSH: return "SSH"
        case .workspaceRouteTailscale: return "Tailscale"
        case .workspaceRouteTooltip: return "Switch quickly between local SSH Tunnel and Tailscale Direct"
        case .phoneVCamButton: return "Phone VCam QR"
        case .phoneVCamSheetTitle: return "Connect Phone VCam via Tailscale"
        case .phoneVCamSheetSubtitle: return "Scan this QR code from a phone on your Tailnet to stream camera frames or open the studio directly."
        case .phoneVCamTargetLabel: return "Target"
        case .phoneVCamTargetComfyReel: return "ComfyReel VCam (/comfyreel/)"
        case .phoneVCamTargetComfyUI: return "ComfyUI (/)"
        case .phoneVCamHttpsBadge: return "HTTPS Secure Context active (Mobile Camera API ready)"
        case .phoneVCamHttpWarning: return "HTTP detected — mobile browsers typically require Tailscale HTTPS Serve for WebRTC/Camera permissions."
        case .phoneVCamCopyURLButton: return "Copy URL"
        case .phoneVCamCopiedToast: return "Copied"
        case .phoneVCamOpenBrowserButton: return "Open on Mac"
        case .phoneVCamSetupGuide: return "1. Install Tailscale on iPhone/Android and sign into the same Tailnet.\n2. Enable MagicDNS + HTTPS in Tailscale Admin DNS settings, then scan the QR code above."

        case .stopAllSessionsButton: return "Kill & Delete All Sessions"
        case .stopAllSessionsConfirmTitle: return "Kill & delete all Google Colab sessions?"
        case .stopAllSessionsConfirmBody: return "This tears down local SSH tunnels, stops all active runtimes (including orphaned [?] assignments), and unassigns GPUs to stop Compute Unit charges."
        case .stopAllSessionsConfirmAction: return "Kill & Delete All"
        case .verifySessionsStoppedButton: return "Verify 0 Active"
        case .orphanedSessionBadge: return "[?] Server Assignment"
        case .orphanedSessionTitle: return "Remote Colab server assignment (outside sessions.json)"
        case .stopVerificationClearTitle: return "Verified: 0 Active Colab Sessions"
        case .stopVerificationClearDetail: return "No remote runtimes or GPU assignments are consuming Compute Units."
        case .stopVerificationRemainingTitle: return "Active Sessions or Assignments Remaining"
        case .stopVerificationRemainingHint: return "Run 'Kill & Delete All Sessions' again or check Google Colab > Manage sessions directly."
        case .stopVerificationUnverifiedTitle: return "Could Not Verify Colab Sessions"
        case .unlistedAssignmentsWarning: return "Account telemetry still reports active Compute assignments not listed by `colab sessions`. Run 'Kill & Delete All Sessions' or verify in Google Colab."

        case .settingsTailscaleSavedButDisabledHint: return "Auth Key is saved in Keychain, but 'Enable Tailscale Direct' above is off — turn it on and restart or re-attach your session for https://*.ts.net."
        case .workspaceHideToolbarButton: return "Hide Web Bar"
        case .workspaceShowToolbarButton: return "Show Web Bar"
        case .toolbarModelsShort: return "Models"

        case .bootProfileLabel: return "Boot Profile"
        case .bootProfileFast: return "Fast"
        case .bootProfileBalanced: return "Balanced"
        case .bootProfileFull: return "Full"
        case .bootProfileCustom: return "Custom"
        case .vramPresetLabel: return "VRAM Preset"
        case .vramPresetAuto: return "Auto"
        case .vramPresetLow: return "Low VRAM"
        case .vramPresetNormal: return "Normal"
        case .vramPresetHigh: return "High + BF16"
        case .vramPresetManual: return "Manual"
        case .sageAttentionToggle: return "Enable SageAttention (L4/A100/H100)"
        case .sageAttentionUnsupportedHint: return "T4 (Turing) does not support SageAttention binary wheels; skipped automatically."
        case .optimizationAdvisorTitle: return "Smart Optimization Hints"
        case .storageHealthLabel: return "Drive & NVMe Storage"
        case .storageCleanupButton: return "Clean Junk"
        case .storageCleanupConfirmTitle: return "Clean junk & stale cache files?"
        case .storageCleanupConfirmAction: return "Clean Now"
        case .storageCleanupDoneStatus: return "Cleanup completed"
        case .bootTotalDurationLabel: return "Total boot time"

        case .driveExplorerTitle: return "Google Drive Explorer"
        case .driveDisconnectedTitle: return "Google Drive Not Connected"
        case .driveDisconnectedBody: return "Start a Colab GPU session or re-attach an active runtime to browse Drive, upload LoRA datasets, and edit captions."
        case .driveUploadFilesButton: return "Upload Files"
        case .driveUploadFolderButton: return "Upload Folder"
        case .driveNewFolderButton: return "New Folder"
        case .driveRefreshButton: return "Refresh"
        case .driveSearchPlaceholder: return "Filter by name..."
        case .driveDownloadButton: return "Download"
        case .driveRenameButton: return "Rename"
        case .driveDeleteButton: return "Delete"
        case .driveCopyPathButton: return "Copy Colab Path"
        case .driveSaveTextButton: return "Save Text"
        case .driveProtectedBadge: return "Protected"
        case .driveUseAsDatasetButton: return "Use as LoRA Dataset"
        case .driveEmptyFolderHint: return "Folder is empty. Drag & drop files or dataset folders from Finder here to upload."
        case .driveNewFolderTitle: return "Create New Folder"
        case .driveNewFileButton: return "New File"
        case .driveNewFileTitle: return "Create New Text / Caption / Config File"
        case .driveMoveButton: return "Move"
        case .driveMoveTitle: return "Move to Relative Destination Folder"
        case .driveCreateCaptionButton: return "Caption .txt"
        case .driveSelectModeButton: return "Multi-Select"
        case .driveBatchDeleteButton: return "Delete Selected"
        case .driveDrawerToggleButton: return "Drive Tree"
        case .driveRenameTitle: return "Rename Selected Item"
        case .driveDeleteConfirmTitle: return "Delete this item from Google Drive?"

        case .sessionModeLabel: return "Session Workload (Choose Before GPU)"
        case .sessionModeComfyTitle: return "ComfyUI Studio"
        case .sessionModeComfySubtitle: return "Image/Video workflows, Pixaroma & ComfyReel"
        case .sessionModeTrainingTitle: return "LoRA Training Studio"
        case .sessionModeTrainingSubtitle: return "100% GPU VRAM for LoRA training (AI-Toolkit + Kohya_ss)"
        case .startTrainingButton: return "Start GPU & LoRA Training"
        case .trainingModelFamilyLabel: return "Target Model Family"
        case .trainingModalityImage: return "Image Generation"
        case .trainingModalityVideo: return "Video & Audio-Video"
        case .trainingModalityMusic: return "Music & Song Generation"
        case .trainingObjectiveLabel: return "Training Goal / Focus"
        case .trainingTriggerWordLabel: return "Trigger Word"
        case .trainingTriggerWordPlaceholder: return "e.g. sks_person, real_skin, my_voice..."
        case .trainingPresetPreviewLabel: return "Auto-Generated Preset"
        case .trainingEngineLabel: return "Training Engine"
        case .trainingEngineRecommendedBadge: return "Recommended"
        case .trainingDatasetPathLabel: return "Dataset Folder"
        case .trainingAutoStopToggle: return "Training Guard: Auto-stop GPU after LoRA export completes"
        case .trainingPersistHFCacheToggle: return "Persist HF cache on Google Drive"
        case .trainingGuardBannerTitle: return "LoRA Training Finished — Auto-stopping GPU in"
        case .trainingCancelAutoStopButton: return "Cancel Auto-Stop"
        case .trainingStatusLabel: return "LoRA Training"
        case .trainingStatusIdle: return "Waiting for job"
        case .trainingStatusRunning: return "Training"
        case .trainingStatusSyncing: return "Syncing Drive"
        case .trainingStatusCompleted: return "Completed"
        case .trainingExportedLoraLabel: return "Exported LoRA"
        case .trainingStudioTitle: return "LoRA Training Studio"
        case .trainingStudioSetupGpu: return "GPU ready"
        case .trainingStudioSetupDrive: return "Drive mounted"
        case .trainingStudioSetupFolders: return "%d new · %d kept"
        case .trainingStudioSetupEnv: return "Training env"
        case .trainingStudioSetupDatasets: return "Datasets"
        case .trainingStudioModeAuto: return "Auto"
        case .trainingStudioModeManual: return "Manual"
        case .trainingStudioTrainWithTemplate: return "Train with template"
        case .trainingStudioConfirmAndTrain: return "Confirm & Train"
        case .trainingStudioIdleTimer: return "Idle"
        case .trainingStudioEmptyDataset: return "This folder has no images yet — upload images (.png/.jpg/.webp) and .txt captions to Drive first."
        case .trainingStudioRunNameLabel: return "Run name"
        case .trainingStudioLaunching: return "Launching trainer..."
        case .trainingStudioRunning: return "Trainer running"
        case .trainingStudioPreparing: return "Allocating GPU, mounting Drive, and preparing training folders..."
        case .trainingStudioRankLabel: return "Rank (dim)"
        case .trainingStudioAlphaLabel: return "Alpha"
        case .trainingStudioLearningRateLabel: return "Learning rate"
        case .trainingStudioStepsLabel: return "Steps"
        case .trainingStudioResolutionLabel: return "Resolution / Frames"
        case .trainingStudioGraceLabel: return "Grace after finish (minutes)"
        case .trainingStudioFreeGPUButton: return "Free GPU"
        case .trainingStudioNewFolderButton: return "New folder"
        case .trainingStudioImagesCaptions: return "%d images · %d captions"
        case .trainingStudioDatasetsFound: return "%d dataset(s)"
        case .trainingStudioDatasetLabel: return "Dataset"
        case .trainingStudioProgressTitle: return "Training progress"
        case .trainingStudioCompletedTitle: return "Training finished — LoRA exported"
        case .trainingStudioFailedTitle: return "Training failed"
        case .trainingStudioRefreshButton: return "Rescan"
        case .trainingStudioInvalidForm: return "Check run name, steps, and rank/alpha/LR before training."
        case .trainingTemplateFluxTitle: return "FLUX · Character"
        case .trainingTemplateFluxSubtitle: return "Consistent character/OC, prioritising face and outfit."
        case .trainingTemplateKreaTitle: return "Krea2 · Realistic Skin"
        case .trainingTemplateKreaSubtitle: return "Real skin texture and micro-detail with low LR and weighted timesteps."
        case .trainingCaptionTitle: return "Auto caption dataset images"
        case .trainingCaptionSubtitle: return "Florence-2 describes each image on the GPU and writes <image_name>.txt beside it on Drive (optionally prefixed with the trigger word). Trigger-only mode needs no model download."
        case .trainingCaptionModelLabel: return "Caption model"
        case .trainingCaptionStartButton: return "Generate captions"
        case .trainingCaptionOverwriteToggle: return "Overwrite existing .txt"
        case .trainingCaptionProgressFormat: return "%d/%d images · %@"
        case .trainingCaptionDoneFormat: return "Generated %d captions."
        case .trainingCaptionNonePending: return "Every image already has a .txt caption."
        case .trainingCaptionTriggerHint: return "Trigger-only mode needs a trigger word (e.g. sks_person)."
        case .trainingCaptionNoTunnelError: return "No SSH tunnel available for captioning."
        case .highMemUnsupportedHint: return "This GPU uses a fixed RAM shape on Colab — omitting --high-mem to avoid allocation rejections."
        case .gpuUnavailableRecoveryHint: return "High-tier GPUs via Colab CLI often hit 503/412 from scarce pools or orphaned sessions. Clean old sessions or step down:"
        case .gpuCleanAndRetryButton: return "Clean & Retry"
        case .gpuFallbackButtonFormat: return "Try %@"
        }
    }
}
