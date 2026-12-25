import Foundation

/// Execution status reported by `telemetry_agent.py` during LoRA training runs.
public enum TrainingJobState: String, Codable, Equatable, Hashable, Sendable {
    case idle
    case training
    case syncing
    case completed
    case failed

    public var isActiveWork: Bool {
        self == .training || self == .syncing
    }
}

/// Snapshot of the auto-caption job reported by `telemetry_agent.py` under `caption_status`.
public enum CaptionJobState: String, Codable, Equatable, Hashable, Sendable {
    case idle
    case running
    case completed
    case failed

    public var isActive: Bool { self == .running }
}

public struct CaptionStatusSnapshot: Equatable, Codable, Sendable {
    public let state: CaptionJobState
    public let model: String?
    public let datasetRelPath: String?
    public let total: Int
    public let done: Int
    public let skipped: Int
    public let failed: Int
    public let current: String?
    public let error: String?

    private enum CodingKeys: String, CodingKey {
        case state
        case model
        case datasetRelPath = "dataset_rel_path"
        case total
        case done
        case skipped
        case failed
        case current
        case error
    }

    public init(
        state: CaptionJobState,
        model: String? = nil,
        datasetRelPath: String? = nil,
        total: Int = 0,
        done: Int = 0,
        skipped: Int = 0,
        failed: Int = 0,
        current: String? = nil,
        error: String? = nil
    ) {
        self.state = state
        self.model = model
        self.datasetRelPath = datasetRelPath
        self.total = max(0, total)
        self.done = max(0, done)
        self.skipped = max(0, skipped)
        self.failed = max(0, failed)
        self.current = current
        self.error = error
    }

    public var progressRatio: Double? {
        guard total > 0 else { return nil }
        return min(1.0, Double(done) / Double(total))
    }
}

/// Snapshot of an active or recently finished LoRA training run on Colab.
public struct TrainingStatusSnapshot: Equatable, Codable, Sendable {
    public let state: TrainingJobState
    public let engine: LoRATrainingEngine?
    public let activeJobName: String?
    public let currentStep: Int
    public let totalSteps: Int
    public let lastExportedLora: String?
    public let gpuUtilizationPercent: Double?

    private enum CodingKeys: String, CodingKey {
        case state
        case engine
        case activeJobName = "active_job"
        case currentStep = "step"
        case totalSteps = "total_steps"
        case lastExportedLora = "last_exported_lora"
        case gpuUtilizationPercent = "gpu_util_percent"
    }

    public init(
        state: TrainingJobState,
        engine: LoRATrainingEngine? = nil,
        activeJobName: String? = nil,
        currentStep: Int = 0,
        totalSteps: Int = 0,
        lastExportedLora: String? = nil,
        gpuUtilizationPercent: Double? = nil
    ) {
        self.state = state
        self.engine = engine
        self.activeJobName = activeJobName
        self.currentStep = max(0, currentStep)
        self.totalSteps = max(0, totalSteps)
        self.lastExportedLora = lastExportedLora
        self.gpuUtilizationPercent = gpuUtilizationPercent
    }

    public var progressRatio: Double? {
        guard totalSteps > 0 else { return nil }
        return min(1.0, Double(currentStep) / Double(totalSteps))
    }
}

/// Immutable telemetry snapshot produced every 5s while `AppState == .ready`.
public struct TelemetrySnapshot: Equatable, Codable, Sendable {
    public let gpuName: String
    public let vramUsedBytes: Int64
    public let vramTotalBytes: Int64
    public let ramUsedBytes: Int64
    public let ramTotalBytes: Int64
    public let queueRunningCount: Int
    public let queuePendingCount: Int
    public let idleSeconds: TimeInterval
    public let trainingStatus: TrainingStatusSnapshot?
    public let captionStatus: CaptionStatusSnapshot?
    public let storageHealth: StorageHealthSnapshot?
    public let fetchedAt: Date

    public init(
        gpuName: String,
        vramUsedBytes: Int64,
        vramTotalBytes: Int64,
        ramUsedBytes: Int64,
        ramTotalBytes: Int64,
        queueRunningCount: Int,
        queuePendingCount: Int,
        idleSeconds: TimeInterval,
        trainingStatus: TrainingStatusSnapshot? = nil,
        captionStatus: CaptionStatusSnapshot? = nil,
        storageHealth: StorageHealthSnapshot? = nil,
        fetchedAt: Date = Date()
    ) {
        let trimmedGPU = gpuName.trimmingCharacters(in: .whitespacesAndNewlines)
        self.gpuName = trimmedGPU.isEmpty ? "Colab GPU" : trimmedGPU
        self.vramTotalBytes = max(0, vramTotalBytes)
        self.vramUsedBytes = max(0, vramUsedBytes)
        self.ramTotalBytes = max(0, ramTotalBytes)
        self.ramUsedBytes = max(0, ramUsedBytes)
        let running = max(0, queueRunningCount)
        let pending = max(0, queuePendingCount)
        self.queueRunningCount = running
        self.queuePendingCount = pending
        self.trainingStatus = trainingStatus
        self.captionStatus = captionStatus
        self.storageHealth = storageHealth
        let activeWork = (running + pending > 0)
            || (trainingStatus?.state.isActiveWork == true)
            || (captionStatus?.state.isActive == true)
        self.idleSeconds = activeWork ? 0 : max(0, idleSeconds)
        self.fetchedAt = fetchedAt
    }

    public var hasActiveQueueWork: Bool {
        (queueRunningCount + queuePendingCount > 0)
            || (trainingStatus?.state.isActiveWork == true)
            || (captionStatus?.state.isActive == true)
    }

    public var vramUsageRatio: Double {
        guard vramTotalBytes > 0 else { return 0 }
        return min(1.0, Double(vramUsedBytes) / Double(vramTotalBytes))
    }

    public var ramUsageRatio: Double {
        guard ramTotalBytes > 0 else { return 0 }
        return min(1.0, Double(ramUsedBytes) / Double(ramTotalBytes))
    }
}

/// Origin of a discovered Colab runtime record.
public enum DiscoverySource: String, Codable, Equatable, Hashable, Sendable {
    case cli
    case sessionsJson
}

/// Discovered remote Colab runtime eligible for Re-attach or Stop.
public struct ColabSessionRecord: Equatable, Identifiable, Codable, Hashable, Sendable {
    public let id: String
    public let endpoint: String?
    public let gpu: String?
    public let status: String
    public let source: DiscoverySource
    public let isOrphaned: Bool

    public var name: String { id }
    public var stopIdentifier: String { isOrphaned ? (endpoint ?? id) : id }
    public var canReattach: Bool { !isOrphaned }

    enum CodingKeys: String, CodingKey {
        case id
        case endpoint
        case gpu
        case status
        case source
        case isOrphaned
    }

    public init(
        id: String,
        endpoint: String? = nil,
        gpu: String? = nil,
        status: String,
        source: DiscoverySource,
        isOrphaned: Bool = false
    ) {
        self.id = id
        self.endpoint = endpoint
        self.gpu = gpu
        self.status = status
        self.source = source
        self.isOrphaned = isOrphaned
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        endpoint = try container.decodeIfPresent(String.self, forKey: .endpoint)
        gpu = try container.decodeIfPresent(String.self, forKey: .gpu)
        status = try container.decode(String.self, forKey: .status)
        source = try container.decode(DiscoverySource.self, forKey: .source)
        isOrphaned = try container.decodeIfPresent(Bool.self, forKey: .isOrphaned) ?? false
    }
}

/// Post-stop audit status confirming whether zero Colab runtimes remain assigned.
public enum StopVerificationResult: Equatable, Sendable {
    case verifiedClear(terminatedCount: Int, remainingBalance: Double?, verifiedAt: Date)
    case remainingActive(sessionsCount: Int, assignmentsCount: Int, burnRatePerHour: Double?, verifiedAt: Date)
    case unverified(detail: String, verifiedAt: Date)
}

/// Download mode supported by the integrated model downloader.
public enum DownloadMode: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case single
    case batch
}

/// Input payload for downloading models into `MyDrive/ComfyUI_Data/models/`.
public struct ModelDownloadRequest: Equatable, Codable, Sendable {
    public var mode: DownloadMode
    public var url: String
    public var folder: String
    public var customFilename: String?
    public var batchText: String
    public var civitaiApiKey: String?
    public var hfToken: String?
    public var skipExisting: Bool

    public init(
        mode: DownloadMode = .single,
        url: String = "",
        folder: String = "checkpoints",
        customFilename: String? = nil,
        batchText: String = "",
        civitaiApiKey: String? = nil,
        hfToken: String? = nil,
        skipExisting: Bool = true
    ) {
        self.mode = mode
        self.url = url
        self.folder = folder
        self.customFilename = customFilename
        self.batchText = batchText
        self.civitaiApiKey = civitaiApiKey
        self.hfToken = hfToken
        self.skipExisting = skipExisting
    }

    /// Validates input fields according to `data-model.md` constraints.
    public var isValid: Bool {
        switch mode {
        case .single:
            guard Self.isValidHTTPURL(url) else { return false }
            guard !folder.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else { return false }
            if let filename = customFilename?.trimmingCharacters(in: .whitespacesAndNewlines), !filename.isEmpty {
                return Self.isValidSingleSegmentFilename(filename)
            }
            return true
        case .batch:
            return !batchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }

    public static func isValidHTTPURL(_ rawURL: String) -> Bool {
        let trimmed = rawURL.trimmingCharacters(in: .whitespacesAndNewlines)
        guard let parsed = URL(string: trimmed),
              let scheme = parsed.scheme?.lowercased(),
              (scheme == "http" || scheme == "https"),
              let host = parsed.host,
              !host.isEmpty else {
            return false
        }
        return true
    }

    public static func isValidSingleSegmentFilename(_ filename: String) -> Bool {
        let trimmed = filename.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed != ".",
              trimmed != "..",
              !trimmed.contains("/"),
              !trimmed.contains("\\"),
              !trimmed.contains("\n"),
              !trimmed.contains("\r") else {
            return false
        }
        return true
    }

    /// Canonical ComfyUI model folder names synchronized with `ComfyColab_App/config/model_folders.json`.
    public static let canonicalFolders: [String] = [
        "checkpoints",
        "loras",
        "vae",
        "clip",
        "clip_vision",
        "controlnet",
        "diffusion_models",
        "unet",
        "upscale_models",
        "ipadapter",
        "embeddings",
        "style_models",
        "animatediff_models",
        "audio_encoders",
        "model_patches",
        "text_encoders",
        "detection",
        "latent_upscale_models",
        "videodepthanything",
        "frame_interpolation",
        "photomaker",
        "insightface",
        "facerestore_models",
        "SEEDVR2",
        "background_removal",
        "rembg",
        "birefnet",
        "rmbg",
        "inspyrenet",
        "modnet",
        "flux",
        "sdxl",
        "sana",
        "wan",
        "hunyuan_video",
        "cogvideox",
        "ltx_video"
    ]

    /// Normalizes both `folder | url | filename` and `[folder]\nurl | filename` batch lines for `comfycolab download --batch-file`.
    public static func normalizedBatchText(_ rawBatchText: String) -> String {
        let rawLines = rawBatchText
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")

        var normalizedLines: [String] = []
        var activeSectionFolder: String?

        for rawLine in rawLines {
            let trimmed = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            if trimmed.isEmpty {
                continue
            }
            if trimmed.hasPrefix("#") {
                normalizedLines.append(trimmed)
                continue
            }
            if trimmed.hasPrefix("[") && trimmed.hasSuffix("]") {
                let sectionName = String(trimmed.dropFirst().dropLast())
                    .trimmingCharacters(in: .whitespacesAndNewlines)
                if !sectionName.isEmpty {
                    activeSectionFolder = sectionName
                }
                normalizedLines.append(trimmed)
                continue
            }

            let parts = trimmed
                .split(separator: "|", omittingEmptySubsequences: false)
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }

            if parts.count >= 2,
               !parts[0].isEmpty,
               !isValidHTTPURL(parts[0]),
               isValidHTTPURL(parts[1]) {
                let folder = parts[0]
                let url = parts[1]
                let filename = parts.count >= 3 ? parts[2] : ""
                if activeSectionFolder?.caseInsensitiveCompare(folder) != .orderedSame {
                    normalizedLines.append("[\(folder)]")
                    activeSectionFolder = folder
                }
                if filename.isEmpty {
                    normalizedLines.append(url)
                } else {
                    normalizedLines.append("\(url) | \(filename)")
                }
            } else {
                normalizedLines.append(trimmed)
            }
        }

        return normalizedLines.joined(separator: "\n")
    }

    /// Counts valid HTTP(S) download entries in `rawBatchText` across both supported batch formats.
    public static func validBatchEntryCount(in rawBatchText: String) -> Int {
        let normalized = normalizedBatchText(rawBatchText)
        return normalized
            .components(separatedBy: "\n")
            .reduce(into: 0) { count, line in
                let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !trimmed.isEmpty,
                      !trimmed.hasPrefix("#"),
                      !(trimmed.hasPrefix("[") && trimmed.hasSuffix("]")) else {
                    return
                }
                let firstField = trimmed
                    .split(separator: "|", maxSplits: 1, omittingEmptySubsequences: false)
                    .first?
                    .trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                if isValidHTTPURL(firstField) {
                    count += 1
                }
            }
    }
}

/// Typed errors emitted by `ColabOrchestrator.runModelDownload(_:)`.
public enum ModelDownloadError: Error, Equatable, LocalizedError, Sendable {
    case sessionNotReady
    case controlSocketUnavailable
    case downloadAlreadyInProgress
    case invalidRequest
    case cancelled
    case commandFailed(exitCode: Int32, detail: String)

    public func localizedMessage(language: AppLanguage) -> String {
        switch (self, language) {
        case (.sessionNotReady, .vi):
            return "Phiên Colab chưa sẵn sàng để tải mô hình."
        case (.sessionNotReady, .en):
            return "Colab session is not ready for model downloads."
        case (.controlSocketUnavailable, .vi):
            return "Không tìm thấy kênh điều khiển SSH dùng chung (ControlMaster)."
        case (.controlSocketUnavailable, .en):
            return "Shared SSH ControlMaster socket is unavailable."
        case (.downloadAlreadyInProgress, .vi):
            return "Đang có tác vụ tải mô hình khác chạy trên phiên này."
        case (.downloadAlreadyInProgress, .en):
            return "Another model download is already running on this session."
        case (.invalidRequest, .vi):
            return "Thông tin tải mô hình không hợp lệ."
        case (.invalidRequest, .en):
            return "Model download request parameters are invalid."
        case (.cancelled, .vi):
            return "Tác vụ tải mô hình đã bị hủy."
        case (.cancelled, .en):
            return "Model download was cancelled."
        case (.commandFailed(let exitCode, let detail), .vi):
            let suffix = detail.isEmpty ? "" : " (\(detail))"
            return "Tải mô hình thất bại (mã thoát \(exitCode))\(suffix)"
        case (.commandFailed(let exitCode, let detail), .en):
            let suffix = detail.isEmpty ? "" : " (\(detail))"
            return "Model download failed (exit code \(exitCode))\(suffix)"
        }
    }

    public var errorDescription: String? {
        localizedMessage(language: .vi)
    }
}
