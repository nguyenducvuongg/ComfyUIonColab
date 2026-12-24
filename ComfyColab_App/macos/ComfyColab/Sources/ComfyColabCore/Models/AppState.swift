import Foundation

/// Distinguishes how `colab drivemount` expects confirmation on the PTY.
public enum DrivePromptKind: Equatable, Hashable, Sendable {
    case pressEnter
    case pasteCode
}

/// Ordered setup phases emitted by `comfycolab serve-headless` via `[COMFYCOLAB_STAGE:<RAW>]`.
public enum BootstrapStage: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case REPO_SYNC
    case DRIVE_CHECK
    case COMFY_CORE
    case TRAINING_ENV
    case SYMLINKS
    case PATCHES
    case TRAINING_SYNC
    case CUSTOM_NODES
    case LAUNCHING
    case READY

    public var progress: Double {
        switch self {
        case .REPO_SYNC:
            return 0.10
        case .DRIVE_CHECK:
            return 0.20
        case .COMFY_CORE:
            return 0.35
        case .TRAINING_ENV:
            return 0.45
        case .SYMLINKS:
            return 0.50
        case .PATCHES:
            return 0.60
        case .TRAINING_SYNC:
            return 0.70
        case .CUSTOM_NODES:
            return 0.75
        case .LAUNCHING:
            return 0.90
        case .READY:
            return 1.00
        }
    }

    public var stringKey: AppStringKey {
        switch self {
        case .REPO_SYNC:
            return .stageRepoSync
        case .DRIVE_CHECK:
            return .stageDriveCheck
        case .COMFY_CORE:
            return .stageComfyCore
        case .TRAINING_ENV:
            return .stageTrainingEnv
        case .SYMLINKS:
            return .stageSymlinks
        case .PATCHES:
            return .stagePatches
        case .TRAINING_SYNC:
            return .stageTrainingSync
        case .CUSTOM_NODES:
            return .stageCustomNodes
        case .LAUNCHING:
            return .stageLaunching
        case .READY:
            return .stageReady
        }
    }
}

/// Typed failure classifier for local environment, Colab auth/provisioning, SSH tunnel, and bootstrap errors.
public enum AppError: Error, Equatable, Hashable, LocalizedError, Sendable {
    case cliMissing
    case sshKeyGenerationFailed(detail: String)
    case colabAuthFailed(detail: String)
    case driveMountTimeout
    case gpuUnavailable(gpu: GPUType, detail: String)
    case freeTierRestricted(detail: String)
    case sshConcurrencyLimit429
    case localPortBusy(range: ClosedRange<Int>)
    case bootstrapFailed(detail: String)
    case unknown(detail: String)

    public func localizedMessage(language: AppLanguage) -> String {
        switch self {
        case .cliMissing:
            return AppStrings.text(.errorCliMissing, language: language)
        case .sshKeyGenerationFailed(let detail):
            return "\(AppStrings.text(.errorSshKeyGenerationFailed, language: language)) (\(detail))"
        case .colabAuthFailed(let detail):
            return "\(AppStrings.text(.errorColabAuthFailed, language: language)) (\(detail))"
        case .driveMountTimeout:
            return AppStrings.text(.errorDriveMountTimeout, language: language)
        case .gpuUnavailable(let gpu, let detail):
            let prefix = AppStrings.text(.errorGpuUnavailable, language: language)
            return "\(prefix) [\(gpu.rawValue)] (\(detail))"
        case .freeTierRestricted(let detail):
            return "\(AppStrings.text(.errorFreeTierRestricted, language: language)) (\(detail))"
        case .sshConcurrencyLimit429:
            return AppStrings.text(.errorSshConcurrencyLimit429, language: language)
        case .localPortBusy(let range):
            return "\(AppStrings.text(.errorLocalPortBusy, language: language)) (\(range.lowerBound)–\(range.upperBound))"
        case .bootstrapFailed(let detail):
            return "\(AppStrings.text(.errorBootstrapFailed, language: language)) (\(detail))"
        case .unknown(let detail):
            return "\(AppStrings.text(.errorUnknown, language: language)) (\(detail))"
        }
    }

    public var errorDescription: String? {
        localizedMessage(language: .vi)
    }
}

/// Canonical session lifecycle state machine.
public enum AppState: Equatable, Sendable {
    case idle
    case preFlight
    case waitingForColabAuth(authURL: URL?)
    case provisioning(gpu: GPUConfig)
    case waitingForDriveAuth(authURL: URL?, promptKind: DrivePromptKind, deadline: Date)
    case bootstrapping(stage: BootstrapStage, progress: Double)
    case ready(localURL: URL)
    case reconnecting(attempt: Int, maxAttempts: Int)
    case stopping
    case error(AppError)

    /// True whenever the app is actively managing or tearing down a session flow.
    public var isActiveSession: Bool {
        switch self {
        case .idle, .preFlight, .error:
            return false
        case .waitingForColabAuth, .provisioning, .waitingForDriveAuth, .bootstrapping, .ready, .reconnecting, .stopping:
            return true
        }
    }

    /// True once a remote Colab VM may be allocated and incurring Compute Units.
    public var hasRemoteRuntime: Bool {
        switch self {
        case .idle, .preFlight, .waitingForColabAuth, .provisioning, .stopping, .error:
            return false
        case .waitingForDriveAuth, .bootstrapping, .ready, .reconnecting:
            return true
        }
    }
}
