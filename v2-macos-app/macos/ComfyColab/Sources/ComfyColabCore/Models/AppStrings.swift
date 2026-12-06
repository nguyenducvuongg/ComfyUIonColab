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
    case stageSymlinks
    case stagePatches
    case stageCustomNodes
    case stageLaunching
    case stageReady

    // Pre-Flight Checks
    case preFlightTitle
    case preFlightColabCLI
    case preFlightSSHKey
    case preFlightCLISettings
    case preFlightReady
    case preFlightMissingAction
    case preFlightInstalling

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
    case reattachButton
    case stopExistingSessionButton

    // Auth Sheets
    case colabAuthTitle
    case colabAuthInstruction
    case colabAuthCodePlaceholder
    case colabAuthOpenBrowser
    case colabAuthSubmit
    case driveAuthTitle
    case driveAuthPressEnterInstruction
    case driveAuthPasteCodeInstruction
    case driveAuthCodePlaceholder
    case driveAuthConfirmButton
    case driveAuthCountdownLabel
    case cancelButton

    // Telemetry & Menu Bar
    case telemetryTitle
    case telemetryGPULabel
    case telemetryVRAMLabel
    case telemetryRAMLabel
    case telemetryQueueLabel
    case telemetryIdleLabel
    case telemetryUptimeLabel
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
    case sleepWarningNotificationTitle
    case sleepWarningNotificationBody

    // Settings
    case settingsTitle
    case settingsSessionName
    case settingsDriveDataPath
    case settingsPreferredLocalPort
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

    // Embedded WebView
    case webViewReload
    case webViewBack
    case webViewForward
    case webViewDownloadSavedTitle
    case webViewDownloadSavedBody

    // Model Downloader
    case downloaderTitle
    case downloaderButton
    case downloaderModeSingle
    case downloaderModeBatch
    case downloaderUrlLabel
    case downloaderFolderLabel
    case downloaderCustomFilenameLabel
    case downloaderBatchPlaceholder
    case downloaderCivitaiKeyLabel
    case downloaderHfTokenLabel
    case downloaderSkipExisting
    case downloaderStartButton
    case downloaderTokenRedactedNote

    // Log Console
    case logConsoleTitle
    case logConsoleClear
    case logConsoleCopy
    case logConsoleEmpty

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
        case .stageSymlinks: return "Liên kết models, input, output và workflows..."
        case .stagePatches: return "Áp dụng bản vá tương thích và tối ưu..."
        case .stageCustomNodes: return "Khôi phục và cập nhật Custom Nodes..."
        case .stageLaunching: return "Khởi động máy chủ ComfyUI trên GPU..."
        case .stageReady: return "Máy chủ ComfyUI đã sẵn sàng"

        case .preFlightTitle: return "Kiểm tra môi trường máy Mac"
        case .preFlightColabCLI: return "Công cụ google-colab-cli (colab)"
        case .preFlightSSHKey: return "Khóa SSH Ed25519 (~/.ssh/id_ed25519)"
        case .preFlightCLISettings: return "Cấu hình colab-cli (tắt kiểm tra cập nhật nền)"
        case .preFlightReady: return "Môi trường đã sẵn sàng"
        case .preFlightMissingAction: return "Cài đặt & sửa tự động"
        case .preFlightInstalling: return "Đang cài đặt thành phần còn thiếu..."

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
        case .reattachButton: return "Nối lại phiên này"
        case .stopExistingSessionButton: return "Dừng phiên cũ"

        case .colabAuthTitle: return "Xác thực tài khoản Google Colab"
        case .colabAuthInstruction: return "Đăng nhập Google trên trình duyệt vừa mở, sao chép mã xác thực và dán vào ô bên dưới:"
        case .colabAuthCodePlaceholder: return "Dán mã xác thực OAuth tại đây..."
        case .colabAuthOpenBrowser: return "Mở lại trang đăng nhập"
        case .colabAuthSubmit: return "Xác nhận mã"
        case .driveAuthTitle: return "Cấp quyền gắn kết Google Drive"
        case .driveAuthPressEnterInstruction: return "Hoàn tất cấp quyền Google Drive trên trình duyệt vừa mở, sau đó nhấn Tiếp tục bên dưới."
        case .driveAuthPasteCodeInstruction: return "Sao chép mã cấp quyền Google Drive từ trình duyệt và dán vào ô bên dưới:"
        case .driveAuthCodePlaceholder: return "Dán mã cấp quyền Google Drive..."
        case .driveAuthConfirmButton: return "Tiếp tục"
        case .driveAuthCountdownLabel: return "Thời gian còn lại"
        case .cancelButton: return "Hủy"

        case .telemetryTitle: return "Giám sát tài nguyên GPU"
        case .telemetryGPULabel: return "GPU"
        case .telemetryVRAMLabel: return "VRAM"
        case .telemetryRAMLabel: return "RAM"
        case .telemetryQueueLabel: return "Hàng đợi"
        case .telemetryIdleLabel: return "Thời gian rảnh"
        case .telemetryUptimeLabel: return "Thời gian chạy"
        case .menuBarQuitButton: return "Thoát ComfyColab"

        case .idleWarningNotificationTitle: return "GPU sắp tự động dừng"
        case .idleWarningNotificationBody: return "ComfyUI đã rảnh liên tục và sẽ tự tắt GPU sau 2 phút nữa để tiết kiệm Compute Units."
        case .idleAutoStopNotificationTitle: return "Đã tự động dừng GPU"
        case .idleAutoStopNotificationBody: return "Phiên GPU Colab đã được tắt tự động do hết thời gian rảnh cấu hình."
        case .quitConfirmTitle: return "Phiên GPU Colab vẫn đang chạy"
        case .quitConfirmMessage: return "Thoát mà không dừng GPU sẽ tiếp tục tiêu tốn Compute Units. Bạn muốn xử lý thế nào?"
        case .quitStopAndExitButton: return "Dừng GPU rồi thoát"
        case .quitKeepRunningAndExitButton: return "Giữ GPU chạy nền và thoát"
        case .sleepWarningNotificationTitle: return "Máy Mac sắp ngủ trong khi GPU đang chạy"
        case .sleepWarningNotificationBody: return "Tiến trình ComfyUI trên Colab vẫn tiếp tục chạy; ứng dụng sẽ tự nối lại SSH khi máy thức dậy."

        case .settingsTitle: return "Cài đặt ComfyColab"
        case .settingsSessionName: return "Tên phiên Colab"
        case .settingsDriveDataPath: return "Đường dẫn kho Drive"
        case .settingsPreferredLocalPort: return "Cổng cục bộ ưu tiên"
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

        case .webViewReload: return "Tải lại"
        case .webViewBack: return "Quay lại"
        case .webViewForward: return "Tiến tới"
        case .webViewDownloadSavedTitle: return "Đã tải tệp xuống"
        case .webViewDownloadSavedBody: return "Tệp đã được lưu vào thư mục Tải về (Downloads)."

        case .downloaderTitle: return "Tải mô hình AI vào Google Drive"
        case .downloaderButton: return "Tải Model"
        case .downloaderModeSingle: return "Đơn lẻ"
        case .downloaderModeBatch: return "Hàng loạt"
        case .downloaderUrlLabel: return "Đường dẫn tải (URL)"
        case .downloaderFolderLabel: return "Danh mục thư mục"
        case .downloaderCustomFilenameLabel: return "Tên tệp tùy chọn (không bắt buộc)"
        case .downloaderBatchPlaceholder: return "[checkpoints]\nhttps://example.com/model.safetensors | custom_name.safetensors"
        case .downloaderCivitaiKeyLabel: return "CivitAI API Key (tùy chọn)"
        case .downloaderHfTokenLabel: return "HuggingFace Token (tùy chọn)"
        case .downloaderSkipExisting: return "Bỏ qua nếu tệp đã tồn tại"
        case .downloaderStartButton: return "Bắt đầu tải lên Drive"
        case .downloaderTokenRedactedNote: return "API key và token được truyền an toàn và luôn được ẩn khỏi nhật ký."

        case .logConsoleTitle: return "Nhật ký hệ thống"
        case .logConsoleClear: return "Xóa nhật ký"
        case .logConsoleCopy: return "Sao chép"
        case .logConsoleEmpty: return "Chưa có dòng nhật ký nào."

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
        case .stageSymlinks: return "Linking models, input, output, and workflows..."
        case .stagePatches: return "Applying compatibility and performance patches..."
        case .stageCustomNodes: return "Restoring and updating Custom Nodes..."
        case .stageLaunching: return "Starting ComfyUI server on GPU..."
        case .stageReady: return "ComfyUI server is ready"

        case .preFlightTitle: return "macOS Environment Check"
        case .preFlightColabCLI: return "google-colab-cli (colab)"
        case .preFlightSSHKey: return "Ed25519 SSH Key (~/.ssh/id_ed25519)"
        case .preFlightCLISettings: return "colab-cli settings (auto-update check disabled)"
        case .preFlightReady: return "Environment ready"
        case .preFlightMissingAction: return "Install & Fix Automatically"
        case .preFlightInstalling: return "Installing missing prerequisites..."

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
        case .reattachButton: return "Re-attach Session"
        case .stopExistingSessionButton: return "Stop Existing Session"

        case .colabAuthTitle: return "Authenticate Google Colab"
        case .colabAuthInstruction: return "Sign in with Google in the opened browser tab, then paste the authorization code below:"
        case .colabAuthCodePlaceholder: return "Paste OAuth authorization code here..."
        case .colabAuthOpenBrowser: return "Re-open Sign-In Page"
        case .colabAuthSubmit: return "Submit Code"
        case .driveAuthTitle: return "Authorize Google Drive Mount"
        case .driveAuthPressEnterInstruction: return "Approve Google Drive access in the opened browser tab, then click Continue below."
        case .driveAuthPasteCodeInstruction: return "Copy the Google Drive authorization code from your browser and paste it below:"
        case .driveAuthCodePlaceholder: return "Paste Google Drive authorization code..."
        case .driveAuthConfirmButton: return "Continue"
        case .driveAuthCountdownLabel: return "Time remaining"
        case .cancelButton: return "Cancel"

        case .telemetryTitle: return "GPU Resource Telemetry"
        case .telemetryGPULabel: return "GPU"
        case .telemetryVRAMLabel: return "VRAM"
        case .telemetryRAMLabel: return "RAM"
        case .telemetryQueueLabel: return "Queue"
        case .telemetryIdleLabel: return "Idle Time"
        case .telemetryUptimeLabel: return "Uptime"
        case .menuBarQuitButton: return "Quit ComfyColab"

        case .idleWarningNotificationTitle: return "GPU Auto-Stop Warning"
        case .idleWarningNotificationBody: return "ComfyUI has been idle and will stop the Colab GPU in 2 minutes to save Compute Units."
        case .idleAutoStopNotificationTitle: return "GPU Stopped Automatically"
        case .idleAutoStopNotificationBody: return "The Colab GPU runtime was stopped after reaching the configured idle timeout."
        case .quitConfirmTitle: return "Colab GPU Session Still Active"
        case .quitConfirmMessage: return "Quitting without stopping the GPU will keep consuming Compute Units. How would you like to proceed?"
        case .quitStopAndExitButton: return "Stop GPU & Quit"
        case .quitKeepRunningAndExitButton: return "Keep GPU Running & Quit"
        case .sleepWarningNotificationTitle: return "Mac Entering Sleep While GPU Is Active"
        case .sleepWarningNotificationBody: return "ComfyUI continues running on Colab; ComfyColab will automatically reconnect SSH on wake."

        case .settingsTitle: return "ComfyColab Settings"
        case .settingsSessionName: return "Colab Session Name"
        case .settingsDriveDataPath: return "Google Drive Data Path"
        case .settingsPreferredLocalPort: return "Preferred Local Port"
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

        case .webViewReload: return "Reload"
        case .webViewBack: return "Back"
        case .webViewForward: return "Forward"
        case .webViewDownloadSavedTitle: return "Download Saved"
        case .webViewDownloadSavedBody: return "File saved safely to your Downloads folder."

        case .downloaderTitle: return "Download AI Models to Google Drive"
        case .downloaderButton: return "Download Models"
        case .downloaderModeSingle: return "Single URL"
        case .downloaderModeBatch: return "Batch List"
        case .downloaderUrlLabel: return "Model Download URL"
        case .downloaderFolderLabel: return "Target Folder Category"
        case .downloaderCustomFilenameLabel: return "Custom Filename (optional)"
        case .downloaderBatchPlaceholder: return "[checkpoints]\nhttps://example.com/model.safetensors | custom_name.safetensors"
        case .downloaderCivitaiKeyLabel: return "CivitAI API Key (optional)"
        case .downloaderHfTokenLabel: return "HuggingFace Token (optional)"
        case .downloaderSkipExisting: return "Skip if file already exists"
        case .downloaderStartButton: return "Start Download to Drive"
        case .downloaderTokenRedactedNote: return "API keys and tokens are transmitted securely and redacted from all logs."

        case .logConsoleTitle: return "Live System Logs"
        case .logConsoleClear: return "Clear Logs"
        case .logConsoleCopy: return "Copy"
        case .logConsoleEmpty: return "No log entries yet."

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
        }
    }
}
