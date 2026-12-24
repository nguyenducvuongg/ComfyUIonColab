import Foundation

/// How the ComfyUI interface is presented once the tunnel is ready.
public enum OpenMode: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case externalBrowser
    case embeddedWebView
}

/// Supported UI localizations (Vietnamese primary, English secondary).
public enum AppLanguage: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case vi
    case en

    public var displayName: String {
        switch self {
        case .vi:
            return "Tiếng Việt"
        case .en:
            return "English"
        }
    }
}

/// Pre-launch boot speed vs freshness preset exposed directly in the macOS UI.
public enum BootProfile: String, Codable, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case fast
    case balanced
    case full
    case custom

    public var id: String { rawValue }

    /// Standard presets shown in UI segmented controls.
    public static let selectableCases: [BootProfile] = [.fast, .balanced, .full]

    /// Applies profile toggles while preserving user connection/path preferences.
    public func applying(to settings: AppSettings) -> AppSettings {
        var updated = settings
        updated.bootProfile = self
        switch self {
        case .fast:
            updated.updateNodes = false
            updated.installVideoNodes = false
            updated.useDriveBackup = true
            updated.installComfyReel = false
        case .balanced:
            updated.updateNodes = true
            updated.installVideoNodes = true
            updated.useDriveBackup = true
            updated.installComfyReel = false
        case .full:
            updated.updateNodes = true
            updated.installVideoNodes = true
            updated.useDriveBackup = true
            updated.installComfyReel = true
        case .custom:
            break
        }
        return updated
    }

    /// Infers matching preset from current boolean toggles (or `.custom` when customized).
    public static func inferred(from settings: AppSettings) -> BootProfile {
        if !settings.updateNodes && !settings.installVideoNodes && settings.useDriveBackup && !settings.installComfyReel {
            return .fast
        }
        if settings.updateNodes && settings.installVideoNodes && settings.useDriveBackup && !settings.installComfyReel {
            return .balanced
        }
        if settings.updateNodes && settings.installVideoNodes && settings.useDriveBackup && settings.installComfyReel {
            return .full
        }
        return .custom
    }
}

/// GPU-matched ComfyUI memory & precision preset.
public enum VRAMOptimizationPreset: String, Codable, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case auto
    case lowVRAM
    case normalVRAM
    case highVRAM
    case manual

    public var id: String { rawValue }

    /// Resolves recommended ComfyUI launch flags for `gpu`.
    public func resolvedComfyArgs(for gpu: GPUType) -> [String] {
        switch self {
        case .auto:
            switch gpu {
            case .t4:
                return ["--lowvram"]
            case .l4, .g4:
                return ["--normalvram"]
            case .a100, .h100:
                return ["--highvram", "--bf16-unet"]
            }
        case .lowVRAM:
            return ["--lowvram"]
        case .normalVRAM:
            return ["--normalvram"]
        case .highVRAM:
            return ["--highvram", "--bf16-unet"]
        case .manual:
            return []
        }
    }
}

/// Persisted user preferences stored under `com.comfycolab.app`.
public struct AppSettings: Codable, Equatable, Sendable {
    public static let userDefaultsKey = "com.comfycolab.app.settings"
    public static let defaultSessionName = "comfy-app"
    public static let defaultDriveDataPath = "/content/drive/MyDrive/ComfyUI_Data"
    public static let defaultLocalPort = 8188
    public static let defaultIdleStopMinutes = 20
    public static let defaultTailscaleHostname = "colab-comfy"

    public var sessionName: String
    public var driveDataPath: String
    public var preferredLocalPort: Int
    public var idleStopMinutes: Int
    public var updateNodes: Bool
    public var installVideoNodes: Bool
    public var useDriveBackup: Bool
    public var enableOutputToInputSync: Bool
    public var installComfyReel: Bool
    public var enableTailscaleHybrid: Bool
    public var tailscaleHostname: String
    public var preferTailscaleWorkspaceURL: Bool
    public var openMode: OpenMode
    public var language: AppLanguage
    public var extraArgs: String
    public var autoCheckForUpdates: Bool
    public var bootProfile: BootProfile
    public var vramPreset: VRAMOptimizationPreset
    public var enableSageAttention: Bool

    public static let `default` = AppSettings()

    private enum CodingKeys: String, CodingKey {
        case sessionName
        case driveDataPath
        case preferredLocalPort
        case idleStopMinutes
        case updateNodes
        case installVideoNodes
        case useDriveBackup
        case enableOutputToInputSync
        case installComfyReel
        case enableTailscaleHybrid
        case tailscaleHostname
        case preferTailscaleWorkspaceURL
        case openMode
        case language
        case extraArgs
        case autoCheckForUpdates
        case bootProfile
        case vramPreset
        case enableSageAttention
    }

    public init(
        sessionName: String = AppSettings.defaultSessionName,
        driveDataPath: String = AppSettings.defaultDriveDataPath,
        preferredLocalPort: Int = AppSettings.defaultLocalPort,
        idleStopMinutes: Int = AppSettings.defaultIdleStopMinutes,
        updateNodes: Bool = true,
        installVideoNodes: Bool = true,
        useDriveBackup: Bool = true,
        enableOutputToInputSync: Bool = true,
        installComfyReel: Bool = false,
        enableTailscaleHybrid: Bool = false,
        tailscaleHostname: String = AppSettings.defaultTailscaleHostname,
        preferTailscaleWorkspaceURL: Bool = true,
        openMode: OpenMode = .externalBrowser,
        language: AppLanguage = .vi,
        extraArgs: String = "",
        autoCheckForUpdates: Bool = true,
        bootProfile: BootProfile = .balanced,
        vramPreset: VRAMOptimizationPreset = .auto,
        enableSageAttention: Bool = true
    ) {
        self.sessionName = sessionName
        self.driveDataPath = driveDataPath
        self.preferredLocalPort = preferredLocalPort
        self.idleStopMinutes = idleStopMinutes
        self.updateNodes = updateNodes
        self.installVideoNodes = installVideoNodes
        self.useDriveBackup = useDriveBackup
        self.enableOutputToInputSync = enableOutputToInputSync
        self.installComfyReel = installComfyReel
        self.enableTailscaleHybrid = enableTailscaleHybrid
        self.tailscaleHostname = tailscaleHostname
        self.preferTailscaleWorkspaceURL = preferTailscaleWorkspaceURL
        self.openMode = openMode
        self.language = language
        self.extraArgs = extraArgs
        self.autoCheckForUpdates = autoCheckForUpdates
        self.bootProfile = bootProfile
        self.vramPreset = vramPreset
        self.enableSageAttention = enableSageAttention
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let defaults = AppSettings.default
        self.sessionName = try container.decodeIfPresent(String.self, forKey: .sessionName) ?? defaults.sessionName
        self.driveDataPath = try container.decodeIfPresent(String.self, forKey: .driveDataPath) ?? defaults.driveDataPath
        self.preferredLocalPort = try container.decodeIfPresent(Int.self, forKey: .preferredLocalPort) ?? defaults.preferredLocalPort
        self.idleStopMinutes = try container.decodeIfPresent(Int.self, forKey: .idleStopMinutes) ?? defaults.idleStopMinutes
        self.updateNodes = try container.decodeIfPresent(Bool.self, forKey: .updateNodes) ?? defaults.updateNodes
        self.installVideoNodes = try container.decodeIfPresent(Bool.self, forKey: .installVideoNodes) ?? defaults.installVideoNodes
        self.useDriveBackup = try container.decodeIfPresent(Bool.self, forKey: .useDriveBackup) ?? defaults.useDriveBackup
        self.enableOutputToInputSync = try container.decodeIfPresent(Bool.self, forKey: .enableOutputToInputSync) ?? defaults.enableOutputToInputSync
        self.installComfyReel = try container.decodeIfPresent(Bool.self, forKey: .installComfyReel) ?? defaults.installComfyReel
        self.enableTailscaleHybrid = try container.decodeIfPresent(Bool.self, forKey: .enableTailscaleHybrid) ?? defaults.enableTailscaleHybrid
        self.tailscaleHostname = try container.decodeIfPresent(String.self, forKey: .tailscaleHostname) ?? defaults.tailscaleHostname
        self.preferTailscaleWorkspaceURL = try container.decodeIfPresent(Bool.self, forKey: .preferTailscaleWorkspaceURL) ?? defaults.preferTailscaleWorkspaceURL
        self.openMode = try container.decodeIfPresent(OpenMode.self, forKey: .openMode) ?? defaults.openMode
        self.language = try container.decodeIfPresent(AppLanguage.self, forKey: .language) ?? defaults.language
        self.extraArgs = try container.decodeIfPresent(String.self, forKey: .extraArgs) ?? defaults.extraArgs
        self.autoCheckForUpdates = try container.decodeIfPresent(Bool.self, forKey: .autoCheckForUpdates) ?? defaults.autoCheckForUpdates
        self.bootProfile = try container.decodeIfPresent(BootProfile.self, forKey: .bootProfile) ?? defaults.bootProfile
        self.vramPreset = try container.decodeIfPresent(VRAMOptimizationPreset.self, forKey: .vramPreset) ?? defaults.vramPreset
        self.enableSageAttention = try container.decodeIfPresent(Bool.self, forKey: .enableSageAttention) ?? defaults.enableSageAttention
    }

    /// Range of 12 local TCP ports probed when binding the SSH tunnel (`preferredLocalPort...(preferredLocalPort + 11)`).
    public var localPortProbeRange: ClosedRange<Int> {
        let start = Self.isValidLocalPort(preferredLocalPort) ? preferredLocalPort : Self.defaultLocalPort
        let upper = min(65535, start + 11)
        return start...upper
    }

    public static func isValidSessionName(_ name: String) -> Bool {
        name.range(of: "\\A[a-z0-9][a-z0-9-]{1,31}\\z", options: .regularExpression) != nil
    }

    public static func isValidTailscaleHostname(_ name: String) -> Bool {
        isValidSessionName(name)
    }

    public static func isValidDriveDataPath(_ path: String) -> Bool {
        path.hasPrefix("/") && path.count > 1 && !path.contains("\n") && !path.contains("\r")
    }

    public static func isValidLocalPort(_ port: Int) -> Bool {
        (1024...65535).contains(port)
    }

    public static func isValidIdleStopMinutes(_ minutes: Int) -> Bool {
        minutes == 0 || (5...240).contains(minutes)
    }

    public static func load(from defaults: UserDefaults = .standard) -> AppSettings {
        guard let data = defaults.data(forKey: userDefaultsKey),
              let decoded = try? JSONDecoder().decode(AppSettings.self, from: data) else {
            return .default
        }
        return decoded
    }

    public func save(to defaults: UserDefaults = .standard) {
        if let data = try? JSONEncoder().encode(self) {
            defaults.set(data, forKey: Self.userDefaultsKey)
        }
    }
}
