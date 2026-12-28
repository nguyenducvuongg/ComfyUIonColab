import Foundation

/// HTTP response returned by `TelemetryHTTPFetching`.
public struct TelemetryHTTPResponse: Equatable, Sendable {
    public let statusCode: Int
    public let data: Data

    public init(statusCode: Int, data: Data) {
        self.statusCode = statusCode
        self.data = data
    }
}

/// Abstracts HTTP GET calls against ComfyUI `/system_stats` and `/queue` for deterministic testing.
public protocol TelemetryHTTPFetching: Sendable {
    func fetch(url: URL) async throws -> TelemetryHTTPResponse
}

private final class SharedEphemeralTelemetrySession: @unchecked Sendable {
    let session: URLSession

    init(timeoutSeconds: TimeInterval) {
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeoutSeconds
        config.timeoutIntervalForResource = timeoutSeconds
        self.session = URLSession(configuration: config)
    }

    deinit {
        session.invalidateAndCancel()
    }
}

/// Default `URLSession`-backed fetcher reusing one ephemeral session across telemetry polls.
public struct URLSessionTelemetryFetcher: TelemetryHTTPFetching, Sendable {
    public let timeoutSeconds: TimeInterval
    private let sharedSession: SharedEphemeralTelemetrySession

    public init(timeoutSeconds: TimeInterval = 4.0) {
        let clamped = max(0.2, timeoutSeconds)
        self.timeoutSeconds = clamped
        self.sharedSession = SharedEphemeralTelemetrySession(timeoutSeconds: clamped)
    }

    public func fetch(url: URL) async throws -> TelemetryHTTPResponse {
        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.timeoutInterval = timeoutSeconds

        let (data, response) = try await sharedSession.session.data(for: request)
        guard let http = response as? HTTPURLResponse else {
            throw TelemetryServiceError.invalidHTTPResponse
        }
        return TelemetryHTTPResponse(statusCode: http.statusCode, data: data)
    }
}

/// Errors thrown during telemetry HTTP fetching or payload decoding.
public enum TelemetryServiceError: Error, Equatable, Sendable {
    case invalidHTTPResponse
    case httpStatus(Int)
    case invalidPayload(String)
}

public extension TelemetrySnapshot {
    var vramUsedMB: Double {
        Double(vramUsedBytes) / 1_048_576.0
    }

    var vramTotalMB: Double {
        Double(vramTotalBytes) / 1_048_576.0
    }

    var vramUsedGB: Double {
        Double(vramUsedBytes) / 1_073_741_824.0
    }

    var vramTotalGB: Double {
        Double(vramTotalBytes) / 1_073_741_824.0
    }

    var ramUsedMB: Double {
        Double(ramUsedBytes) / 1_048_576.0
    }

    var ramTotalMB: Double {
        Double(ramTotalBytes) / 1_048_576.0
    }

    var ramUsedGB: Double {
        Double(ramUsedBytes) / 1_073_741_824.0
    }

    var ramTotalGB: Double {
        Double(ramTotalBytes) / 1_073_741_824.0
    }
}

private final class TelemetryTaskHolder: @unchecked Sendable {
    private let lock = NSLock()
    private var task: Task<Void, Never>?

    func replace(with newTask: Task<Void, Never>?) {
        let previous: Task<Void, Never>? = lock.withLock {
            let old = task
            task = newTask
            return old
        }
        previous?.cancel()
    }

    func cancel() {
        replace(with: nil)
    }
}

/// Polls ComfyUI `/system_stats` and `/queue` over the SSH port forward every 5 seconds.
@MainActor
public final class TelemetryService: TelemetryMonitoring {
    private let fetcher: any TelemetryHTTPFetching
    public let pollIntervalSeconds: TimeInterval

    private let taskHolder = TelemetryTaskHolder()
    private var pollGeneration: UInt64 = 0
    public private(set) var consecutiveFailures: Int = 0

    public init(
        fetcher: any TelemetryHTTPFetching = URLSessionTelemetryFetcher(),
        pollIntervalSeconds: TimeInterval = 5.0
    ) {
        self.fetcher = fetcher
        self.pollIntervalSeconds = max(0.005, pollIntervalSeconds)
    }

    deinit {
        taskHolder.cancel()
    }

    /// Starts periodic polling against `<baseURL>/system_stats` and `<baseURL>/queue`.
    public func startMonitoring(
        baseURL: URL,
        onSnapshot: @escaping @MainActor (TelemetrySnapshot) -> Void,
        onConsecutiveFailures: @escaping @MainActor (Int) -> Void
    ) {
        stopMonitoring()

        pollGeneration &+= 1
        let generation = pollGeneration
        consecutiveFailures = 0
        let intervalNanoseconds = UInt64(pollIntervalSeconds * 1_000_000_000)

        let task = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                guard let self, self.pollGeneration == generation else { break }

                do {
                    let snapshot = try await self.fetchSnapshot(baseURL: baseURL, idleSeconds: 0)
                    guard !Task.isCancelled, self.pollGeneration == generation else { break }
                    self.consecutiveFailures = 0
                    onSnapshot(snapshot)
                } catch is CancellationError {
                    break
                } catch {
                    if Task.isCancelled { break }
                    guard self.pollGeneration == generation else { break }
                    self.consecutiveFailures += 1
                    onConsecutiveFailures(self.consecutiveFailures)
                }

                guard !Task.isCancelled, self.pollGeneration == generation else { break }
                do {
                    try await Task.sleep(nanoseconds: intervalNanoseconds)
                } catch {
                    break
                }
            }
        }

        taskHolder.replace(with: task)
    }

    /// Stops periodic polling and cancels any in-flight sleep/timer task.
    public func stopMonitoring() {
        pollGeneration &+= 1
        consecutiveFailures = 0
        taskHolder.cancel()
    }

    /// Fetches `/system_stats` and `/queue` concurrently and decodes a `TelemetrySnapshot`.
    public func fetchSnapshot(
        baseURL: URL,
        idleSeconds: TimeInterval = 0
    ) async throws -> TelemetrySnapshot {
        let statsURL = baseURL.appendingPathComponent("system_stats")
        let queueURL = baseURL.appendingPathComponent("queue")

        async let statsFetch = fetcher.fetch(url: statsURL)
        async let queueFetch = fetcher.fetch(url: queueURL)

        let (statsResponse, queueResponse) = try await (statsFetch, queueFetch)

        guard (200..<300).contains(statsResponse.statusCode) else {
            throw TelemetryServiceError.httpStatus(statsResponse.statusCode)
        }
        guard (200..<300).contains(queueResponse.statusCode) else {
            throw TelemetryServiceError.httpStatus(queueResponse.statusCode)
        }

        return try Self.decode(
            systemStatsData: statsResponse.data,
            queueData: queueResponse.data,
            idleSeconds: idleSeconds
        )
    }

    /// Decodes ComfyUI `/system_stats` and `/queue` JSON payloads into an immutable `TelemetrySnapshot`.
    nonisolated public static func decode(
        systemStatsData: Data,
        queueData: Data,
        idleSeconds: TimeInterval = 0,
        fetchedAt: Date = Date()
    ) throws -> TelemetrySnapshot {
        guard let statsObject = try? JSONSerialization.jsonObject(with: systemStatsData, options: []),
              let statsDict = statsObject as? [String: Any],
              (statsDict["system"] != nil || statsDict["devices"] != nil) else {
            throw TelemetryServiceError.invalidPayload("Invalid /system_stats JSON payload")
        }

        guard let queueObject = try? JSONSerialization.jsonObject(with: queueData, options: []),
              let queueDict = queueObject as? [String: Any] else {
            throw TelemetryServiceError.invalidPayload("Invalid /queue JSON payload")
        }

        let runningArray = queueDict["queue_running"] as? [Any]
        let pendingArray = queueDict["queue_pending"] as? [Any]
        guard runningArray != nil || pendingArray != nil else {
            throw TelemetryServiceError.invalidPayload("Missing queue_running/queue_pending in /queue")
        }

        let systemDict = statsDict["system"] as? [String: Any]
        let ramTotal = int64Value(systemDict?["ram_total"]) ?? 0
        let ramFree = int64Value(systemDict?["ram_free"]) ?? ramTotal
        let ramUsed = max(0, ramTotal - ramFree)

        let devices = (statsDict["devices"] as? [[String: Any]]) ?? []
        let primaryDevice = selectPrimaryDevice(from: devices)
        let gpuName = (primaryDevice?["name"] as? String) ?? ""
        let vramTotal = int64Value(primaryDevice?["vram_total"]) ?? 0
        let vramFree = int64Value(primaryDevice?["vram_free"]) ?? vramTotal
        let vramUsed = max(0, vramTotal - vramFree)

        var decodedTrainingStatus: TrainingStatusSnapshot?
        if let trainingObj = queueDict["training_status"] as? [String: Any],
           let trainingData = try? JSONSerialization.data(withJSONObject: trainingObj, options: []) {
            decodedTrainingStatus = try? JSONDecoder().decode(TrainingStatusSnapshot.self, from: trainingData)
        }

        var decodedCaptionStatus: CaptionStatusSnapshot?
        if let captionObj = queueDict["caption_status"] as? [String: Any],
           let captionData = try? JSONSerialization.data(withJSONObject: captionObj, options: []) {
            decodedCaptionStatus = try? JSONDecoder().decode(CaptionStatusSnapshot.self, from: captionData)
        }

        var decodedStorage: StorageHealthSnapshot?
        if let storageObj = statsDict["storage"] as? [String: Any],
           let storageData = try? JSONSerialization.data(withJSONObject: storageObj, options: []) {
            decodedStorage = try? JSONDecoder().decode(StorageHealthSnapshot.self, from: storageData)
        }

        return TelemetrySnapshot(
            gpuName: gpuName,
            vramUsedBytes: vramUsed,
            vramTotalBytes: vramTotal,
            ramUsedBytes: ramUsed,
            ramTotalBytes: ramTotal,
            queueRunningCount: runningArray?.count ?? 0,
            queuePendingCount: pendingArray?.count ?? 0,
            idleSeconds: idleSeconds,
            trainingStatus: decodedTrainingStatus,
            captionStatus: decodedCaptionStatus,
            storageHealth: decodedStorage,
            fetchedAt: fetchedAt
        )
    }

    nonisolated private static func selectPrimaryDevice(from devices: [[String: Any]]) -> [String: Any]? {
        if let accelerator = devices.first(where: { device in
            let type = (device["type"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
            let name = (device["name"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() ?? ""
            if let type, !type.isEmpty {
                return type != "cpu"
            }
            return name != "cpu" && !name.isEmpty
        }) {
            return accelerator
        }
        return devices.first
    }

    nonisolated private static func int64Value(_ raw: Any?) -> Int64? {
        guard let raw, !(raw is Bool) else { return nil }
        if let value = raw as? Int64 { return value }
        if let value = raw as? Int { return Int64(value) }
        if let value = raw as? UInt64 { return Int64(clamping: value) }
        if let value = raw as? Double { return Int64(value) }
        if let value = raw as? NSNumber { return value.int64Value }
        return nil
    }
}
