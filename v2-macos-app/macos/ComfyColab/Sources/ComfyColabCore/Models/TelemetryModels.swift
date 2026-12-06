import Foundation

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
        self.idleSeconds = (running + pending > 0) ? 0 : max(0, idleSeconds)
        self.fetchedAt = fetchedAt
    }

    public var hasActiveQueueWork: Bool {
        queueRunningCount + queuePendingCount > 0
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
    public let gpu: String?
    public let status: String
    public let source: DiscoverySource

    public var name: String { id }

    public init(id: String, gpu: String? = nil, status: String, source: DiscoverySource) {
        self.id = id
        self.gpu = gpu
        self.status = status
        self.source = source
    }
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
}
