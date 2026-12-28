#if canImport(AppKit)
import AppKit
#endif
import Combine
import Foundation

/// Discovers active Colab sessions via `<colab> sessions` and `~/.config/colab-cli/sessions.json`.
public protocol SessionDiscovering: Sendable {
    func discoverSessions(colabBinaryURL: URL?) async throws -> [ColabSessionRecord]
    func verifySessionAlive(sessionName: String, colabBinaryURL: URL) async -> Bool
}

public extension SessionDiscovering {
    func verifySessionAlive(sessionName: String, colabBinaryURL: URL) async -> Bool {
        true
    }
}

/// Default `google-colab-cli` session discovery with `sessions.json` fallback.
public struct ColabSessionDiscovery: SessionDiscovering, Sendable {
    public let commandRunner: any PreFlightCommandRunning
    public let sessionsFileURL: URL
    public let timeoutSeconds: TimeInterval

    public init(
        commandRunner: any PreFlightCommandRunning = SystemPreFlightCommandRunner(),
        sessionsFileURL: URL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config", isDirectory: true)
            .appendingPathComponent("colab-cli", isDirectory: true)
            .appendingPathComponent("sessions.json", isDirectory: false),
        timeoutSeconds: TimeInterval = 15.0
    ) {
        self.commandRunner = commandRunner
        self.sessionsFileURL = sessionsFileURL
        self.timeoutSeconds = timeoutSeconds
    }

    public func discoverSessions(colabBinaryURL: URL?) async throws -> [ColabSessionRecord] {
        if let colabBinaryURL {
            do {
                let result = try await CommandTimeoutExecutor.run(
                    commandRunner: commandRunner,
                    executableURL: colabBinaryURL,
                    arguments: ["sessions"],
                    environment: nil,
                    timeoutSeconds: timeoutSeconds
                )
                if result.exitCode == 0 {
                    let parsed = PTYOutputParser.parseSessionsList(result.stdout)
                    if !parsed.isEmpty {
                        return parsed
                    }
                    let cleaned = PTYOutputParser.stripANSI(result.stdout)
                    if cleaned.contains("No active sessions found") {
                        return []
                    }
                }
            } catch {
                // Fall back to local sessions.json cache when CLI invocation fails or times out.
            }
        }

        return readSessionsJSONFallback()
    }

    public func verifySessionAlive(sessionName: String, colabBinaryURL: URL) async -> Bool {
        do {
            let result = try await CommandTimeoutExecutor.run(
                commandRunner: commandRunner,
                executableURL: colabBinaryURL,
                arguments: ["status", "-s", sessionName],
                environment: nil,
                timeoutSeconds: timeoutSeconds
            )
            if result.exitCode == 0 {
                return true
            }
            let combined = PTYOutputParser.stripANSI(result.stdout + "\n" + result.stderr).lowercased()
            if combined.contains("no such command") || combined.contains("unrecognized arguments") {
                return true
            }
            return false
        } catch {
            return true
        }
    }

    private func readSessionsJSONFallback() -> [ColabSessionRecord] {
        guard FileManager.default.fileExists(atPath: sessionsFileURL.path),
              let data = try? Data(contentsOf: sessionsFileURL),
              !data.isEmpty,
              let jsonObject = try? JSONSerialization.jsonObject(with: data, options: []) else {
            return []
        }

        var records: [ColabSessionRecord] = []

        if let dict = jsonObject as? [String: Any] {
            for sessionName in dict.keys.sorted() {
                guard let entry = dict[sessionName] as? [String: Any] else { continue }
                let endpoint = (entry["endpoint"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let gpu = normalizeAcceleratorValue(entry["accelerator"] ?? entry["gpu"])
                let rawStatus = (entry["status"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let status = (rawStatus?.isEmpty == false) ? rawStatus! : "running"
                records.append(
                    ColabSessionRecord(
                        id: sessionName,
                        endpoint: endpoint?.isEmpty == false ? endpoint : nil,
                        gpu: gpu,
                        status: status,
                        source: .sessionsJson
                    )
                )
            }
        } else if let array = jsonObject as? [[String: Any]] {
            for entry in array {
                let rawID = (entry["name"] as? String) ?? (entry["id"] as? String)
                guard let sessionName = rawID?.trimmingCharacters(in: .whitespacesAndNewlines), !sessionName.isEmpty else {
                    continue
                }
                let endpoint = (entry["endpoint"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let gpu = normalizeAcceleratorValue(entry["accelerator"] ?? entry["gpu"])
                let rawStatus = (entry["status"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines)
                let status = (rawStatus?.isEmpty == false) ? rawStatus! : "running"
                records.append(
                    ColabSessionRecord(
                        id: sessionName,
                        endpoint: endpoint?.isEmpty == false ? endpoint : nil,
                        gpu: gpu,
                        status: status,
                        source: .sessionsJson
                    )
                )
            }
        }

        return records
    }

    private func normalizeAcceleratorValue(_ rawValue: Any?) -> String? {
        guard let str = rawValue as? String else { return nil }
        let trimmed = str.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              trimmed.caseInsensitiveCompare("None") != .orderedSame,
              trimmed.caseInsensitiveCompare("null") != .orderedSame,
              trimmed != "-" else {
            return nil
        }
        return trimmed
    }
}

/// Probes local HTTP endpoints over the SSH port forward during bootstrap and reconnect.
public protocol LocalHealthProbing: Sendable {
    func isComfyUIReady(at baseURL: URL) async -> Bool
    func isWebSurfaceReady(at baseURL: URL) async -> Bool
}

public extension LocalHealthProbing {
    func isWebSurfaceReady(at baseURL: URL) async -> Bool {
        await isComfyUIReady(at: baseURL)
    }
}

private final class SharedEphemeralHealthSession: @unchecked Sendable {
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

/// Default `URLSession` probe reusing one ephemeral session across probes.
public struct URLSessionHealthProbe: LocalHealthProbing, Sendable {
    public let timeoutSeconds: TimeInterval
    private let sharedSession: SharedEphemeralHealthSession

    public init(timeoutSeconds: TimeInterval = 2.0) {
        self.timeoutSeconds = timeoutSeconds
        self.sharedSession = SharedEphemeralHealthSession(timeoutSeconds: timeoutSeconds)
    }

    public func isComfyUIReady(at baseURL: URL) async -> Bool {
        let statsURL = baseURL.appendingPathComponent("system_stats")
        var request = URLRequest(url: statsURL)
        request.httpMethod = "GET"
        request.timeoutInterval = timeoutSeconds

        do {
            let (data, response) = try await sharedSession.session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return false
            }
            let parsed = try JSONSerialization.jsonObject(with: data, options: [])
            return parsed is [String: Any]
        } catch {
            return false
        }
    }

    public func isWebSurfaceReady(at baseURL: URL) async -> Bool {
        var request = URLRequest(url: baseURL)
        request.httpMethod = "GET"
        request.timeoutInterval = timeoutSeconds

        do {
            let (_, response) = try await sharedSession.session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return false
            }
            return (200..<400).contains(http.statusCode)
        } catch {
            return false
        }
    }
}

/// Abstracts opening browser URLs so OAuth and ComfyUI external launch are testable without UI side effects.
public protocol BrowserOpening: Sendable {
    @MainActor
    @discardableResult
    func open(_ url: URL) -> Bool
}

public struct WorkspaceBrowserOpener: BrowserOpening, Sendable {
    public init() {}

    @MainActor
    @discardableResult
    public func open(_ url: URL) -> Bool {
        #if canImport(AppKit)
        return NSWorkspace.shared.open(url)
        #else
        return false
        #endif
    }
}

/// Telemetry monitoring interface consumed by `ColabOrchestrator`.
@MainActor
public protocol TelemetryMonitoring: AnyObject {
    func startMonitoring(
        baseURL: URL,
        onSnapshot: @escaping @MainActor (TelemetrySnapshot) -> Void,
        onConsecutiveFailures: @escaping @MainActor (Int) -> Void
    )
    func stopMonitoring()
}

/// Idle watchdog interface consumed by `ColabOrchestrator`.
@MainActor
public protocol IdleWatchdogMonitoring: AnyObject {
    func configure(
        idleStopMinutes: Int,
        onWarning: @escaping @MainActor (TimeInterval) -> Void,
        onTimeout: @escaping @MainActor () -> Void
    )
    func updateLimitMinutes(_ minutes: Int)
    func pause()
    func resume()
    func recordSnapshot(_ snapshot: TelemetrySnapshot, isReconnecting: Bool)
    func reset()
}

private final class OnceContinuationGate<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Value, Error>?

    init(_ continuation: CheckedContinuation<Value, Error>) {
        self.continuation = continuation
    }

    func resumeOnce(with result: Result<Value, Error>) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(with: result)
    }
}

private final class ReadinessModeBox: @unchecked Sendable {
    private let lock = NSLock()
    private var kind: SessionKind
    private var isPrepared = false

    init(initialKind: SessionKind) {
        self.kind = initialKind
    }

    func get() -> SessionKind {
        lock.lock()
        defer { lock.unlock() }
        return kind
    }

    func set(_ newKind: SessionKind) {
        lock.lock()
        kind = newKind
        lock.unlock()
    }

    func markPrepared() {
        lock.lock()
        isPrepared = true
        lock.unlock()
    }

    func prepared() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        return isPrepared
    }
}

private final class TunnelRaceCoordinator: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<TunnelAttemptOutcome, Never>?
    private var tasks: [Task<Void, Never>] = []
    private var isCancelled = false

    func attach(continuation: CheckedContinuation<TunnelAttemptOutcome, Never>) {
        lock.lock()
        if isCancelled {
            lock.unlock()
            continuation.resume(returning: .exited(-1))
            return
        }
        self.continuation = continuation
        lock.unlock()
    }

    func register(_ task: Task<Void, Never>) {
        lock.lock()
        let cancelled = isCancelled
        if !cancelled {
            tasks.append(task)
        }
        lock.unlock()
        if cancelled {
            task.cancel()
        }
    }

    func resumeOnce(with outcome: TunnelAttemptOutcome) {
        lock.lock()
        let pending = continuation
        continuation = nil
        let activeTasks = tasks
        tasks.removeAll()
        lock.unlock()
        for task in activeTasks {
            task.cancel()
        }
        pending?.resume(returning: outcome)
    }

    func cancel() {
        lock.lock()
        isCancelled = true
        let pending = continuation
        continuation = nil
        let activeTasks = tasks
        tasks.removeAll()
        lock.unlock()
        for task in activeTasks {
            task.cancel()
        }
        pending?.resume(returning: .exited(-1))
    }
}

private enum TunnelAttemptOutcome: Sendable {
    case ready
    case exited(Int32)
}

private final class ReadinessProbeGate: @unchecked Sendable {
    private let lock = NSLock()
    private var isOpen: Bool
    private var waiters: [UUID: CheckedContinuation<Void, Never>] = [:]

    init(initiallyOpen: Bool) {
        self.isOpen = initiallyOpen
    }

    func open() {
        lock.lock()
        let alreadyOpen = isOpen
        isOpen = true
        let pending = Array(waiters.values)
        waiters.removeAll()
        lock.unlock()
        if !alreadyOpen {
            for continuation in pending {
                continuation.resume()
            }
        }
    }

    func waitUntilOpen() async {
        let id = UUID()
        await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                lock.lock()
                if isOpen || Task.isCancelled {
                    lock.unlock()
                    continuation.resume()
                } else {
                    waiters[id] = continuation
                    lock.unlock()
                }
            }
        } onCancel: {
            lock.lock()
            let continuation = waiters.removeValue(forKey: id)
            lock.unlock()
            continuation?.resume()
        }
    }
}

enum CommandTimeoutExecutor {
    static func run(
        commandRunner: any PreFlightCommandRunning,
        executableURL: URL,
        arguments: [String],
        environment: [String: String]?,
        timeoutSeconds: TimeInterval
    ) async throws -> PreFlightCommandResult {
        let enforcedTimeout: TimeInterval? = timeoutSeconds > 0 ? timeoutSeconds : nil
        let safetyFallbackSeconds: TimeInterval? = {
            guard let enforcedTimeout else { return nil }
            if let systemRunner = commandRunner as? SystemPreFlightCommandRunner {
                return enforcedTimeout + systemRunner.sigkillGraceSeconds + 1.0
            }
            return enforcedTimeout
        }()

        return try await withCheckedThrowingContinuation { continuation in
            let gate = OnceContinuationGate(continuation)

            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let result = try commandRunner.run(
                        executableURL: executableURL,
                        arguments: arguments,
                        environment: environment,
                        timeoutSeconds: enforcedTimeout
                    )
                    gate.resumeOnce(with: .success(result))
                } catch {
                    gate.resumeOnce(with: .failure(error))
                }
            }

            if let fallback = safetyFallbackSeconds, fallback > 0 {
                let delayNs = UInt64(fallback * 1_000_000_000)
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + .nanoseconds(Int(min(delayNs, UInt64(Int.max))))) {
                    gate.resumeOnce(with: .failure(CommandTimeoutError.timedOut(timeoutSeconds)))
                }
            }
        }
    }
}

final class TaskBag: @unchecked Sendable {
    private let lock = NSLock()
    private var tasks: [UUID: Task<Void, Never>] = [:]

    deinit {
        cancelAll()
    }

    @discardableResult
    func insert(_ task: Task<Void, Never>) -> UUID {
        let id = UUID()
        lock.lock()
        tasks[id] = task
        lock.unlock()
        return id
    }

    func remove(_ id: UUID) {
        lock.lock()
        tasks.removeValue(forKey: id)
        lock.unlock()
    }

    func cancel(_ id: UUID?) {
        guard let id else { return }
        lock.lock()
        let task = tasks.removeValue(forKey: id)
        lock.unlock()
        task?.cancel()
    }

    func cancelAll() {
        lock.lock()
        let active = Array(tasks.values)
        tasks.removeAll()
        lock.unlock()
        for task in active {
            task.cancel()
        }
    }
}

/// Coordinates pre-flight validation, Colab GPU provisioning, Drive mounting, single SSH tunnel lifecycle, and reconnects.
@MainActor
public final class ColabOrchestrator: ObservableObject {
    @Published public internal(set) var state: AppState = .idle
    @Published public internal(set) var authStatus: ColabAuthStatus = .unknown
    @Published public internal(set) var computeUsage: ColabComputeUsage?
    @Published public internal(set) var savedAccounts: [SavedColabAccount] = []
    @Published public internal(set) var isSigningIn: Bool = false
    @Published public internal(set) var isSwitchingAccount: Bool = false
    @Published public internal(set) var accountActionError: String?
    @Published public private(set) var logs: [String] = []
    @Published public private(set) var logEntries: [LogEntry] = []
    public struct LogEntry: Identifiable, Equatable, Sendable {
        public let id: UInt64
        public let text: String

        public init(id: UInt64, text: String) {
            self.id = id
            self.text = text
        }
    }
    @Published public internal(set) var telemetry: TelemetrySnapshot?
    @Published public internal(set) var existingSessions: [ColabSessionRecord] = []
    @Published public internal(set) var stoppingExistingSessionID: String?
    @Published public internal(set) var isStoppingAllSessions: Bool = false
    @Published public internal(set) var lastStopVerification: StopVerificationResult?
    @Published public internal(set) var activeSessionName: String?
    @Published public internal(set) var hasActiveRemoteRuntime: Bool = false
    @Published public internal(set) var activeLocalPort: Int?
    @Published public internal(set) var activeLocalURL: URL?
    @Published public internal(set) var tailscaleURL: URL?
    @Published public private(set) var hasTailscaleAuthKey: Bool = false
    @Published public private(set) var preFlightReport: PreFlightReport?
    @Published public internal(set) var isDownloadingModel: Bool = false
    @Published public internal(set) var modelDownloadStatus: String?
    @Published public internal(set) var modelDownloadLogs: [String] = []
    @Published public internal(set) var bootStageTimings: [BootStageTiming] = []
    @Published public internal(set) var lastTotalBootSeconds: TimeInterval?
    @Published public internal(set) var storageHealth: StorageHealthSnapshot?
    @Published public internal(set) var isCleaningStorage: Bool = false
    @Published public internal(set) var lastStorageCleanup: StorageCleanupResult?
    @Published public var selectedSessionMode: SessionMode = .comfyUI
    @Published public internal(set) var activeSessionMode: SessionMode = .comfyUI
    @Published public internal(set) var activeTelemetryLocalPort: Int?
    @Published public internal(set) var trainingCompletionCountdownSeconds: Int?
    @Published public internal(set) var lastCompletedTrainingLora: String?
    @Published public internal(set) var trainingStudioPhase: TrainingStudioPhase = .inactive
    @Published public internal(set) var trainingStudioEnteredAt: Date?
    @Published public internal(set) var autoCaptionError: String?
    @Published public internal(set) var autoCaptionNotice: String?
    @Published public var settings: AppSettings

    /// True whenever a remote VM may still be running and incurring Compute Units, including mid-session errors.
    public var canForceStopRemoteRuntime: Bool {
        hasActiveRemoteRuntime || state.hasRemoteRuntime
    }

    public let driveFileService: DriveFileService
    let preFlightService: PreFlightService
    let ptyRunner: any PTYRunning
    let commandRunner: any PreFlightCommandRunning
    let portProbe: any PortProbing
    let sessionDiscovery: any SessionDiscovering
    let authService: any ColabAuthServicing
    let accountVault: any ColabAccountVaulting
    let accountStore: any SavedAccountStoring
    let tailscaleKeyStore: any TailscaleAuthKeyStoring
    let healthProbe: any LocalHealthProbing
    let browserOpener: any BrowserOpening
    let controlMasterExecutor: any ControlMasterExecuting
    var telemetryMonitor: (any TelemetryMonitoring)?
    var idleWatchdog: (any IdleWatchdogMonitoring)?

    let reconnectCooldownSeconds: TimeInterval
    let reconnectAttemptTimeoutSeconds: TimeInterval
    let driveAuthTimeoutSeconds: TimeInterval
    let readinessPollIntervalSeconds: TimeInterval
    let stopTimeoutSeconds: TimeInterval
    let maxReconnectAttempts: Int
    let maxBootstrap429Retries: Int
    let autoOpenBrowserOnReady: Bool
    let maxLogEntries: Int
    let usagePollIntervalSeconds: TimeInterval

    var resolvedColabBinaryURL: URL?
    var activeInteractiveHandle: (any PTYHandleProtocol)?
    var activeInteractiveHandleToken: UUID?
    var activeTunnelHandle: (any PTYHandleProtocol)?
    var activeTunnelGeneration: UInt64 = 0
    var activeControlPath: String?
    var activeDownloadHandle: (any PTYHandleProtocol)?
    var activeDownloadToken: UUID?
    var cancelledDownloadTokens: Set<UUID> = []
    var sessionGeneration: UInt64 = 0
    var activeOperationToken: UUID?
    @Published public internal(set) var activeGPUConfig: GPUConfig = .default
    private var nextLogEntryID: UInt64 = 0
    var authReturnState: AppState?

    let taskBag = TaskBag()
    var tunnelMonitorTaskID: UUID?
    var driveTimeoutTaskID: UUID?
    var usagePollTaskID: UUID?
    var pendingRollbackAccountEmail: String?
    var reconnectTask: Task<Void, Never>?
    var reconnectTaskToken: UUID?
    var activeStopTask: Task<Void, Never>?
    var activeStopTaskToken: UUID?
    private var activeRaceCoordinator: TunnelRaceCoordinator?
    private var didTriggerDriveTimeout = false
    var isIdleWatchdogConfigured = false
    var bootStageProfiler = BootStageProfiler()
    public var onTrainingCompleted: (@MainActor (String?) -> Void)?
    var previousTrainingJobState: TrainingJobState = .idle
    var previousCaptionJobState: CaptionJobState = .idle
    var autoCaptionExpectingCompletion = false
    var trainingAutoStopTaskID: UUID?
    var trainingGraceSecondsOverride: Int?

    public init(
        settings: AppSettings = .load(),
        preFlightService: PreFlightService = PreFlightService(),
        ptyRunner: any PTYRunning = PTYProcessRunner(),
        commandRunner: any PreFlightCommandRunning = SystemPreFlightCommandRunner(),
        portProbe: any PortProbing = SocketPortProbe(),
        sessionDiscovery: (any SessionDiscovering)? = nil,
        authService: (any ColabAuthServicing)? = nil,
        healthProbe: any LocalHealthProbing = URLSessionHealthProbe(),
        browserOpener: any BrowserOpening = WorkspaceBrowserOpener(),
        telemetryMonitor: (any TelemetryMonitoring)? = nil,
        idleWatchdog: (any IdleWatchdogMonitoring)? = nil,
        reconnectCooldownSeconds: TimeInterval = 2.0,
        reconnectAttemptTimeoutSeconds: TimeInterval = 30.0,
        driveAuthTimeoutSeconds: TimeInterval = 120.0,
        readinessPollIntervalSeconds: TimeInterval = 1.5,
        stopTimeoutSeconds: TimeInterval = 15.0,
        maxReconnectAttempts: Int = 5,
        maxBootstrap429Retries: Int = 2,
        autoOpenBrowserOnReady: Bool = true,
        maxLogEntries: Int = 2000,
        accountVault: (any ColabAccountVaulting)? = nil,
        accountStore: (any SavedAccountStoring)? = nil,
        tailscaleKeyStore: any TailscaleAuthKeyStoring = KeychainTailscaleAuthKeyStore(),
        usagePollIntervalSeconds: TimeInterval = 60.0,
        controlMasterExecutor: any ControlMasterExecuting = SystemControlMasterExecutor()
    ) {
        self.settings = settings
        self.preFlightService = preFlightService
        self.ptyRunner = ptyRunner
        self.commandRunner = commandRunner
        self.portProbe = portProbe
        self.sessionDiscovery = sessionDiscovery ?? ColabSessionDiscovery(commandRunner: commandRunner)
        self.authService = authService ?? ColabAuthService(commandRunner: commandRunner)
        let resolvedAccountVault = accountVault ?? KeychainColabAccountVault(commandRunner: commandRunner)
        let resolvedAccountStore = accountStore ?? UserDefaultsSavedAccountStore()
        self.accountVault = resolvedAccountVault
        self.accountStore = resolvedAccountStore
        self.tailscaleKeyStore = tailscaleKeyStore
        self.healthProbe = healthProbe
        self.browserOpener = browserOpener
        self.controlMasterExecutor = controlMasterExecutor
        self.driveFileService = DriveFileService(executor: controlMasterExecutor)
        self.telemetryMonitor = telemetryMonitor
        self.idleWatchdog = idleWatchdog
        self.reconnectCooldownSeconds = max(0, reconnectCooldownSeconds)
        self.reconnectAttemptTimeoutSeconds = max(0.05, reconnectAttemptTimeoutSeconds)
        self.driveAuthTimeoutSeconds = max(0.02, driveAuthTimeoutSeconds)
        self.readinessPollIntervalSeconds = max(0.005, readinessPollIntervalSeconds)
        self.stopTimeoutSeconds = max(0.1, stopTimeoutSeconds)
        self.maxReconnectAttempts = max(1, maxReconnectAttempts)
        self.maxBootstrap429Retries = max(0, maxBootstrap429Retries)
        self.autoOpenBrowserOnReady = autoOpenBrowserOnReady
        self.maxLogEntries = max(100, maxLogEntries)
        self.usagePollIntervalSeconds = max(1.0, usagePollIntervalSeconds)
        self.savedAccounts = resolvedAccountStore.loadAccounts()
        self.hasTailscaleAuthKey = tailscaleKeyStore.hasAuthKey()
    }

    /// Preferred browser/workspace URL (uses Tailscale Direct when enabled and active, falling back to SSH loopback).
    public var preferredWorkspaceURL: URL? {
        if settings.preferTailscaleWorkspaceURL, let tailscaleURL {
            return tailscaleURL
        }
        return activeLocalURL
    }

    public func refreshTailscaleAuthKeyStatus() {
        hasTailscaleAuthKey = tailscaleKeyStore.hasAuthKey()
    }

    public func loadTailscaleAuthKey() -> String {
        tailscaleKeyStore.loadAuthKey() ?? ""
    }

    public func saveTailscaleAuthKey(_ rawKey: String) throws {
        try tailscaleKeyStore.saveAuthKey(rawKey)
        hasTailscaleAuthKey = tailscaleKeyStore.hasAuthKey()
    }

    public func clearTailscaleAuthKey() throws {
        try tailscaleKeyStore.deleteAuthKey()
        hasTailscaleAuthKey = false
    }

    public func refreshPreFlight() {
        let report = preFlightService.inspectEnvironment()
        preFlightReport = report
        if let colabURL = report.colabBinaryURL {
            resolvedColabBinaryURL = colabURL
        }
    }

    public func clearLogs() {
        logs.removeAll()
        logEntries.removeAll()
    }

    public func openComfyUIInBrowser() {
        guard let targetURL = preferredWorkspaceURL ?? activeLocalURL else { return }
        _ = browserOpener.open(targetURL)
    }

    /// Discovers existing remote Colab sessions for Re-attach without provisioning a duplicate VM.
    public func checkExistingSessions() async {
        guard stoppingExistingSessionID == nil else {
            return
        }
        refreshPreFlight()
        let sessionsFileURL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/colab-cli/sessions.json")
        if authStatus == .signedOut && !FileManager.default.fileExists(atPath: sessionsFileURL.path) {
            existingSessions = []
            return
        }
        do {
            let discovered = try await sessionDiscovery.discoverSessions(colabBinaryURL: resolvedColabBinaryURL)
            guard stoppingExistingSessionID == nil else { return }
            existingSessions = discovered
        } catch {
            appendLog("[ColabOrchestrator] Session discovery failed: \(error.localizedDescription)")
        }
    }

    /// Runs the full PreFlight -> Provision -> Drive Mount -> Single SSH Tunnel -> Ready lifecycle.
    public func startSession(gpu config: GPUConfig = .default, mode: SessionMode? = nil) async {
        guard activeOperationToken == nil,
              stoppingExistingSessionID == nil,
              !state.isActiveSession,
              state != .preFlight,
              activeStopTask == nil else {
            appendLog("[ColabOrchestrator] Ignoring startSession because a session lifecycle operation is already active.")
            return
        }

        let opToken = UUID()
        activeOperationToken = opToken
        defer {
            if activeOperationToken == opToken {
                activeOperationToken = nil
            }
        }

        sessionGeneration &+= 1
        var expectedGeneration = sessionGeneration

        if canForceStopRemoteRuntime {
            await stopActiveRuntimeForRestart()
            guard case .idle = state,
                  !Task.isCancelled,
                  activeOperationToken == opToken,
                  sessionGeneration == expectedGeneration else {
                return
            }
            sessionGeneration &+= 1
            expectedGeneration = sessionGeneration
        }

        let resolvedMode = mode ?? selectedSessionMode
        selectedSessionMode = resolvedMode
        activeSessionMode = resolvedMode
        activeTelemetryLocalPort = nil
        resetTrainingGuardState()
        trainingStudioPhase = resolvedMode.isTraining ? .preparing : .inactive
        trainingStudioEnteredAt = nil

        activeGPUConfig = config
        authReturnState = nil
        lastStopVerification = nil
        tailscaleURL = nil
        storageHealth = nil
        lastStorageCleanup = nil
        bootStageProfiler.reset()
        bootStageTimings = []
        lastTotalBootSeconds = nil
        let targetSessionName = validatedSessionName()

        state = .preFlight
        // Ensure no stale local tunnel remains before starting a fresh session.
        await terminateActiveTunnelIfNeeded()
        guard isCurrentSessionGeneration(expectedGeneration) else { return }

        guard let colabURL = await preparePreFlightEnvironment() else {
            return
        }

        appendLog("[ColabOrchestrator] Provisioning session '\(targetSessionName)' with GPU \(config.gpuType.rawValue)\(config.effectiveHighMem ? " (High-RAM)" : "")...")
        state = .provisioning(gpu: config)

        let provisionPassed = await runProvisioningPhase(
            colabURL: colabURL,
            sessionName: targetSessionName,
            gpu: config,
            expectedGeneration: expectedGeneration
        )
        guard provisionPassed, isCurrentSessionGeneration(expectedGeneration) else {
            return
        }

        // VM creation succeeded; track active runtime from this point forward so Force Stop & Quit Guard stay armed.
        hasActiveRemoteRuntime = true
        activeSessionName = targetSessionName

        let driveMountPassed = await runDriveMountPhase(
            colabURL: colabURL,
            sessionName: targetSessionName,
            gpuType: config.gpuType,
            expectedGeneration: expectedGeneration
        )
        guard driveMountPassed, isCurrentSessionGeneration(expectedGeneration) else {
            return
        }

        await establishTunnelAndBootstrap(
            colabBinaryURL: colabURL,
            sessionName: targetSessionName,
            gpuType: config.gpuType,
            initialForceSSH: false,
            initialStage: .REPO_SYNC,
            expectedGeneration: expectedGeneration
        )
    }

    /// Re-attaches to an already-running Colab session (including `Hardware: CPU` or `nil`) using `--force`.
    public func reattachSession(_ record: ColabSessionRecord) async {
        guard record.canReattach else {
            appendLog("[ColabOrchestrator] Skipping re-attach for orphaned session '\(record.id)'; stop/unassign it instead.")
            return
        }
        guard activeOperationToken == nil,
              stoppingExistingSessionID == nil,
              !isStoppingAllSessions,
              !state.isActiveSession,
              state != .preFlight,
              activeStopTask == nil else {
            appendLog("[ColabOrchestrator] Ignoring reattachSession because a session lifecycle operation is already active.")
            return
        }

        let opToken = UUID()
        activeOperationToken = opToken
        defer {
            if activeOperationToken == opToken {
                activeOperationToken = nil
            }
        }

        sessionGeneration &+= 1
        let expectedGeneration = sessionGeneration
        authReturnState = nil
        lastStopVerification = nil
        state = .preFlight

        await terminateActiveTunnelIfNeeded()
        guard isCurrentSessionGeneration(expectedGeneration) else { return }

        guard let colabURL = await preparePreFlightEnvironment() else {
            return
        }

        if record.source == .sessionsJson {
            let isAlive = await sessionDiscovery.verifySessionAlive(sessionName: record.id, colabBinaryURL: colabURL)
            guard isCurrentSessionGeneration(expectedGeneration) else { return }
            if !isAlive {
                existingSessions.removeAll { $0.id == record.id }
                hasActiveRemoteRuntime = false
                activeSessionName = nil
                state = .error(.unknown(detail: "Phiên '\(record.id)' không còn hoạt động trên Colab"))
                return
            }
        }

        let resolvedGPUType = record.gpu.flatMap { GPUType(rawValue: $0.uppercased()) } ?? .t4
        if let rawGPU = record.gpu, GPUType(rawValue: rawGPU.uppercased()) == nil {
            appendLog("[ColabOrchestrator] Re-attaching non-GPU session '\(record.id)' (Hardware: \(rawGPU)).")
        } else {
            appendLog("[ColabOrchestrator] Re-attaching existing session '\(record.id)'...")
        }

        hasActiveRemoteRuntime = true
        activeSessionName = record.id
        activeSessionMode = .comfyUI
        activeTelemetryLocalPort = nil
        resetTrainingGuardState()
        trainingStudioPhase = .inactive
        trainingStudioEnteredAt = nil
        tailscaleURL = nil
        storageHealth = nil
        lastStorageCleanup = nil
        bootStageProfiler.reset()
        bootStageTimings = []
        lastTotalBootSeconds = nil
        activeGPUConfig = GPUConfig(gpuType: resolvedGPUType, highMem: false)

        await establishTunnelAndBootstrap(
            colabBinaryURL: colabURL,
            sessionName: record.id,
            gpuType: resolvedGPUType,
            initialForceSSH: true,
            initialStage: .REPO_SYNC,
            expectedGeneration: expectedGeneration
        )
    }

    /// Sends user authentication input (`colab` OAuth code, Drive `Enter`, or Drive fallback code) to the active PTY.
    public func submitAuthInput(_ input: String) {
        guard let handle = activeInteractiveHandle else {
            return
        }

        switch state {
        case .waitingForColabAuth:
            let payload = input.hasSuffix("\n") ? input : input + "\n"
            do {
                try handle.sendInput(payload)
                state = authReturnState ?? .provisioning(gpu: activeGPUConfig)
                authReturnState = nil
            } catch {
                authReturnState = nil
                state = .error(.colabAuthFailed(detail: error.localizedDescription))
            }

        case .waitingForDriveAuth(_, let promptKind, _):
            let payload: String
            switch promptKind {
            case .pressEnter:
                payload = "\n"
            case .pasteCode:
                payload = input.hasSuffix("\n") ? input : input + "\n"
            }
            do {
                try handle.sendInput(payload)
            } catch {
                state = .error(.colabAuthFailed(detail: error.localizedDescription))
            }

        default:
            break
        }
    }

    /// Re-applies `settings.idleStopMinutes` to `idleWatchdog` when a session is already `.ready` or `.reconnecting`.
    public func refreshIdleWatchdogConfiguration() {
        switch state {
        case .ready, .reconnecting:
            if isIdleWatchdogConfigured {
                idleWatchdog?.updateLimitMinutes(settings.idleStopMinutes)
            } else {
                configureIdleWatchdog()
            }
        default:
            break
        }
    }

    /// Cleanly terminates the prior SSH tunnel, waits cooldown, and reconnects with `--force` without killing VM ComfyUI.
    public func handleUnexpectedTunnelDisconnect() async {
        if let existingTask = reconnectTask {
            await existingTask.value
            return
        }

        guard activeStopTask == nil else {
            return
        }

        switch state {
        case .ready, .reconnecting:
            break
        default:
            return
        }

        let expectedGeneration = sessionGeneration
        let token = UUID()
        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.reconnectTaskToken == token {
                    self.reconnectTask = nil
                    self.reconnectTaskToken = nil
                }
            }
            await self.performReconnectSequence(expectedGeneration: expectedGeneration)
        }
        reconnectTask = task
        reconnectTaskToken = token
        await task.value
    }

    /// Alias matching Task 7/8 reconnect naming.
    public func reconnectTunnel() async {
        await handleUnexpectedTunnelDisconnect()
    }

    /// Updates live telemetry snapshot, runs training auto-stop checks, and forwards to the idle watchdog.
    public func applyTelemetrySnapshot(_ snapshot: TelemetrySnapshot) {
        switch state {
        case .ready:
            telemetry = snapshot
            processTrainingGuardTelemetry(snapshot)
            idleWatchdog?.recordSnapshot(snapshot, isReconnecting: false)
        case .reconnecting:
            telemetry = snapshot
            idleWatchdog?.recordSnapshot(snapshot, isReconnecting: true)
        default:
            break
        }
    }

    /// Triggers reconnect when steady-state telemetry hits 3 consecutive failures.
    public func handleTelemetryPollFailure(consecutiveFailures: Int) async {
        guard consecutiveFailures >= 3, case .ready = state else {
            return
        }
        appendLog("[ColabOrchestrator] Telemetry failed \(consecutiveFailures) consecutive times; reconnecting tunnel...")
        await handleUnexpectedTunnelDisconnect()
    }

    /// Deterministic test helper seeding a `.ready` session with an active tunnel handle #1.
    public func seedReadyStateForTesting(
        localPort: Int = 8188,
        sessionName: String? = nil,
        colabBinaryURL: URL = URL(fileURLWithPath: "/usr/local/bin/colab"),
        tunnelHandle: (any PTYHandleProtocol)? = nil,
        sessionMode: SessionMode = .comfyUI
    ) {
        let name = sessionName ?? validatedSessionName()
        let url = URL(string: "http://127.0.0.1:\(localPort)")!
        resolvedColabBinaryURL = colabBinaryURL
        activeSessionName = name
        activeSessionMode = sessionMode
        hasActiveRemoteRuntime = true
        activeLocalPort = localPort
        activeLocalURL = url
        state = .ready(localURL: url)

        let controlPath = SSHCommandBuilder.defaultControlPath(sessionName: name)
        let resolvedHandle: (any PTYHandleProtocol)?
        if let tunnelHandle {
            resolvedHandle = tunnelHandle
        } else {
            let args = SSHCommandBuilder.buildTunnelArguments(
                colabBinaryPath: colabBinaryURL.path,
                sessionName: name,
                localPort: localPort,
                remotePort: SSHCommandBuilder.defaultRemotePort,
                controlPath: controlPath,
                forceSSH: false,
                remoteCommand: SSHCommandBuilder.buildRemoteBootstrapShellCommand(settings: settings)
            )
            resolvedHandle = try? ptyRunner.spawn(
                executableURL: SSHCommandBuilder.sshExecutableURL,
                arguments: args,
                environment: nil,
                onOutput: { _ in }
            )
        }

        if let handle = resolvedHandle {
            activeTunnelHandle = handle
            activeControlPath = controlPath
            driveFileService.bindConnection(controlPath: controlPath, driveRootPath: settings.driveDataPath)
            activeTunnelGeneration &+= 1
            let generation = activeTunnelGeneration
            let dummyStream = AsyncStream.makeStream(of: String.self)
            let dummyConsumer = Task { @MainActor in
                for await _ in dummyStream.stream {}
            }
            startSteadyStateMonitoring(
                handle: handle,
                generation: generation,
                localURL: url,
                streamContinuation: dummyStream.continuation,
                consumerTask: dummyConsumer
            )
        }
    }

    // MARK: - Private Lifecycle Helpers

    func validatedSessionName() -> String {
        let trimmed = settings.sessionName.trimmingCharacters(in: .whitespacesAndNewlines)
        return AppSettings.isValidSessionName(trimmed) ? trimmed : AppSettings.defaultSessionName
    }

    private func preparePreFlightEnvironment() async -> URL? {
        refreshPreFlight()
        guard let report = preFlightReport, let colabURL = report.colabBinaryURL else {
            state = .error(.cliMissing)
            return nil
        }

        if !report.hasSSHKey {
            do {
                try await preFlightService.ensureEd25519KeyAsync()
            } catch let appError as AppError {
                state = .error(appError)
                return nil
            } catch {
                state = .error(.sshKeyGenerationFailed(detail: error.localizedDescription))
                return nil
            }
        }

        if !report.updateCheckDisabled {
            do {
                try preFlightService.ensureSettingsDisableUpdateCheck()
            } catch let appError as AppError {
                state = .error(appError)
                return nil
            } catch {
                state = .error(.unknown(detail: error.localizedDescription))
                return nil
            }
        }

        refreshPreFlight()
        return colabURL
    }

    private func isCurrentSessionGeneration(_ expectedGeneration: UInt64) -> Bool {
        !Task.isCancelled &&
            sessionGeneration == expectedGeneration &&
            state != .stopping &&
            state != .idle
    }

    private func runProvisioningPhase(
        colabURL: URL,
        sessionName: String,
        gpu: GPUConfig,
        expectedGeneration: UInt64
    ) async -> Bool {
        let streamPair = AsyncStream.makeStream(of: String.self)
        let handle: any PTYHandleProtocol
        do {
            handle = try ptyRunner.spawn(
                executableURL: colabURL,
                arguments: gpu.newCommandArguments(sessionName: sessionName),
                environment: nil
            ) { chunk in
                streamPair.continuation.yield(chunk)
            }
        } catch {
            guard isCurrentSessionGeneration(expectedGeneration) else { return false }
            state = .error(.unknown(detail: "Failed to launch colab new: \(error.localizedDescription)"))
            return false
        }

        let handleToken = UUID()
        activeInteractiveHandle = handle
        activeInteractiveHandleToken = handleToken

        var parser = PTYOutputParser(gpuType: gpu.gpuType)
        var accumulatedOutput = ""
        var openedAuthURLs: Set<URL> = []
        var detectedError: AppError?

        let consumerTask = Task { @MainActor in
            for await chunk in streamPair.stream {
                guard isCurrentSessionGeneration(expectedGeneration) else { break }
                appendLog(chunk)
                accumulatedOutput.append(chunk)
                let signals = parser.feed(chunk, phase: .provisioning)
                for signal in signals {
                    guard isCurrentSessionGeneration(expectedGeneration) else { break }
                    switch signal {
                    case .colabAuthRequired(let authURL):
                        if PTYOutputParser.shouldAutoOpenBrowser(for: .provisioning, output: accumulatedOutput),
                           openedAuthURLs.insert(authURL).inserted {
                            _ = browserOpener.open(authURL)
                        }
                        if case .waitingForColabAuth = state {
                            // Keep original return state
                        } else {
                            authReturnState = state
                        }
                        state = .waitingForColabAuth(authURL: authURL)
                    case .errorDetected(let err):
                        if detectedError == nil {
                            detectedError = err
                        }
                    default:
                        break
                    }
                }
            }
        }

        let exitCode = await handle.waitUntilExit()
        streamPair.continuation.finish()
        await consumerTask.value
        if activeInteractiveHandleToken == handleToken {
            activeInteractiveHandle = nil
            activeInteractiveHandleToken = nil
        }

        guard isCurrentSessionGeneration(expectedGeneration) else { return false }
        authReturnState = nil

        if exitCode == 0 && detectedError == nil {
            return true
        }

        let finalError = detectedError ?? .unknown(detail: "colab new exited with code \(exitCode)")
        state = .error(finalError)
        switch finalError {
        case .gpuUnavailable, .unknown:
            let discovered = (try? await sessionDiscovery.discoverSessions(colabBinaryURL: colabURL)) ?? []
            if sessionGeneration == expectedGeneration {
                existingSessions = discovered
                if !discovered.isEmpty {
                    hasActiveRemoteRuntime = true
                    appendLog("[ColabOrchestrator] Phát hiện \(discovered.count) phiên Colab tồn đọng sau lỗi cấp GPU — hãy dọn phiên cũ trước khi thử lại.")
                }
            }
        default:
            break
        }
        return false
    }

    private func runDriveMountPhase(
        colabURL: URL,
        sessionName: String,
        gpuType: GPUType,
        expectedGeneration: UInt64
    ) async -> Bool {
        let streamPair = AsyncStream.makeStream(of: String.self)
        let handle: any PTYHandleProtocol
        do {
            handle = try ptyRunner.spawn(
                executableURL: colabURL,
                arguments: ["drivemount", "-s", sessionName],
                environment: nil
            ) { chunk in
                streamPair.continuation.yield(chunk)
            }
        } catch {
            guard isCurrentSessionGeneration(expectedGeneration) else { return false }
            state = .error(.unknown(detail: "Failed to launch colab drivemount: \(error.localizedDescription)"))
            return false
        }

        let handleToken = UUID()
        activeInteractiveHandle = handle
        activeInteractiveHandleToken = handleToken
        didTriggerDriveTimeout = false

        var parser = PTYOutputParser(gpuType: gpuType)
        var accumulatedOutput = ""
        var openedDriveURLs: Set<URL> = []
        var detectedError: AppError?

        let consumerTask = Task { @MainActor in
            for await chunk in streamPair.stream {
                guard isCurrentSessionGeneration(expectedGeneration) else { break }
                appendLog(chunk)
                accumulatedOutput.append(chunk)
                let signals = parser.feed(chunk, phase: .driveMount)
                for signal in signals {
                    guard isCurrentSessionGeneration(expectedGeneration) else { break }
                    switch signal {
                    case .driveAuthRequired(let authURL, let promptKind):
                        if let authURL,
                           PTYOutputParser.shouldAutoOpenBrowser(for: .driveMount, output: accumulatedOutput),
                           openedDriveURLs.insert(authURL).inserted {
                            _ = browserOpener.open(authURL)
                        }
                        let deadline = Date().addingTimeInterval(driveAuthTimeoutSeconds)
                        state = .waitingForDriveAuth(authURL: authURL, promptKind: promptKind, deadline: deadline)
                        scheduleDriveAuthTimeout(for: handle, expectedGeneration: expectedGeneration)

                    case .driveAuthPropagated:
                        cancelDriveTimeoutTask()

                    case .errorDetected(let err):
                        if detectedError == nil {
                            detectedError = err
                        }
                        cancelDriveTimeoutTask()

                    default:
                        break
                    }
                }
            }
        }

        let exitCode = await handle.waitUntilExit()
        streamPair.continuation.finish()
        await consumerTask.value
        cancelDriveTimeoutTask()
        if activeInteractiveHandleToken == handleToken {
            activeInteractiveHandle = nil
            activeInteractiveHandleToken = nil
        }

        guard isCurrentSessionGeneration(expectedGeneration) else { return false }

        if didTriggerDriveTimeout {
            state = .error(.driveMountTimeout)
            return false
        }

        if exitCode == 0 && detectedError == nil {
            return true
        }

        let finalError = detectedError ?? .unknown(detail: "colab drivemount exited with code \(exitCode)")
        state = .error(finalError)
        return false
    }

    private func scheduleDriveAuthTimeout(for handle: any PTYHandleProtocol, expectedGeneration: UInt64) {
        cancelDriveTimeoutTask()
        let timeoutSeconds = driveAuthTimeoutSeconds
        let timeoutTask = Task { @MainActor [weak self] in
            let ns = UInt64(max(0.01, timeoutSeconds) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: ns)
            guard !Task.isCancelled, let self, self.isCurrentSessionGeneration(expectedGeneration) else { return }
            guard case .waitingForDriveAuth = self.state else { return }
            self.didTriggerDriveTimeout = true
            self.appendLog("[ColabOrchestrator] Google Drive authorization timed out after \(Int(timeoutSeconds))s.")
            await handle.terminateGracefully(timeout: 3.0)
        }
        driveTimeoutTaskID = taskBag.insert(timeoutTask)
    }

    private func cancelDriveTimeoutTask() {
        taskBag.cancel(driveTimeoutTaskID)
        driveTimeoutTaskID = nil
    }

    private func establishTunnelAndBootstrap(
        colabBinaryURL: URL,
        sessionName: String,
        gpuType: GPUType,
        initialForceSSH: Bool,
        initialStage: BootstrapStage,
        expectedGeneration: UInt64
    ) async {
        var attemptForceSSH = initialForceSSH
        var retriesUsed = 0

        while true {
            guard isCurrentSessionGeneration(expectedGeneration) else { return }
            await terminateActiveTunnelIfNeeded()
            guard isCurrentSessionGeneration(expectedGeneration) else { return }

            guard let localPort = SSHCommandBuilder.findAvailablePort(
                in: settings.localPortProbeRange,
                probe: portProbe
            ) else {
                state = .error(.localPortBusy(range: settings.localPortProbeRange))
                return
            }

            let telemetryLocalPort: Int? = (activeSessionMode.isTraining || initialForceSSH)
                ? SSHCommandBuilder.findSecondaryAvailablePort(
                    in: settings.localPortProbeRange,
                    excluding: localPort,
                    probe: portProbe
                )
                : nil

            let localURL = URL(string: "http://127.0.0.1:\(localPort)")!
            let controlPath = SSHCommandBuilder.defaultControlPath(sessionName: sessionName)
            SSHCommandBuilder.removeStaleControlSocket(at: controlPath)
            let authKey = settings.enableTailscaleHybrid ? tailscaleKeyStore.loadAuthKey() : nil
            let remoteCommand = SSHCommandBuilder.buildRemoteBootstrapShellCommand(
                settings: settings,
                tailscaleAuthKey: authKey,
                gpuType: gpuType,
                sessionMode: activeSessionMode
            )
            let sshArgs = SSHCommandBuilder.buildTunnelArguments(
                colabBinaryPath: colabBinaryURL.path,
                sessionName: sessionName,
                localPort: localPort,
                remotePort: SSHCommandBuilder.defaultRemotePort,
                controlPath: controlPath,
                forceSSH: attemptForceSSH,
                remoteCommand: remoteCommand,
                telemetryLocalPort: telemetryLocalPort
            )

            bootStageProfiler.beginSession(initialStage: initialStage)
            bootStageTimings = bootStageProfiler.timings
            state = .bootstrapping(stage: initialStage, progress: initialStage.progress)

            let streamPair = AsyncStream.makeStream(of: String.self)
            let handle: any PTYHandleProtocol
            do {
                handle = try ptyRunner.spawn(
                    executableURL: SSHCommandBuilder.sshExecutableURL,
                    arguments: sshArgs,
                    environment: nil
                ) { chunk in
                    streamPair.continuation.yield(chunk)
                }
            } catch {
                guard isCurrentSessionGeneration(expectedGeneration) else { return }
                state = .error(.bootstrapFailed(detail: error.localizedDescription))
                return
            }

            let handleToken = UUID()
            activeTunnelHandle = handle
            activeControlPath = controlPath
            activeLocalPort = localPort
            activeTelemetryLocalPort = telemetryLocalPort
            activeTunnelGeneration &+= 1
            let generation = activeTunnelGeneration

            var parser = PTYOutputParser(gpuType: gpuType)
            var accumulatedOutput = ""
            var openedAuthURLs: Set<URL> = []
            var detectedError: AppError?
            let probeGate = ReadinessProbeGate(initiallyOpen: initialForceSSH)
            let readinessModeBox = ReadinessModeBox(initialKind: activeSessionMode.kind)

            let consumerTask = Task { @MainActor in
                var probeOpened = initialForceSSH
                var tailBuffer = ""
                for await chunk in streamPair.stream {
                    guard isCurrentSessionGeneration(expectedGeneration) else { break }
                    appendLog(chunk)
                    accumulatedOutput.append(chunk)
                    if !probeOpened {
                        tailBuffer.append(chunk)
                        if tailBuffer.count > 128 {
                            tailBuffer = String(tailBuffer.suffix(64))
                        }
                        if tailBuffer.contains("[COMFYCOLAB_STAGE:REATTACHED]") {
                            probeOpened = true
                            probeGate.open()
                        }
                    }
                    let signals = parser.feed(chunk, phase: .bootstrapping)
                    for signal in signals {
                        guard isCurrentSessionGeneration(expectedGeneration) else { break }
                        switch signal {
                        case .bootstrapStage(let stage):
                            if stage == .LAUNCHING || stage == .READY {
                                probeOpened = true
                                probeGate.open()
                            }
                            bootStageProfiler.recordStage(stage)
                            bootStageTimings = bootStageProfiler.timings
                            if case .bootstrapping = state {
                                state = .bootstrapping(stage: stage, progress: stage.progress)
                            } else if case .waitingForColabAuth = state {
                                authReturnState = .bootstrapping(stage: stage, progress: stage.progress)
                            }
                        case .colabAuthRequired(let authURL):
                            if PTYOutputParser.shouldAutoOpenBrowser(for: .bootstrapping, output: accumulatedOutput),
                               openedAuthURLs.insert(authURL).inserted {
                                _ = browserOpener.open(authURL)
                            }
                            if case .waitingForColabAuth = state {
                                // Preserve existing return state
                            } else {
                                authReturnState = state
                            }
                            activeInteractiveHandle = handle
                            activeInteractiveHandleToken = handleToken
                            state = .waitingForColabAuth(authURL: authURL)
                        case .errorDetected(let err):
                            if detectedError == nil {
                                detectedError = err
                            }
                            if err == .sshConcurrencyLimit429 {
                                await handle.terminateGracefully(timeout: 3.0)
                            }
                        case .tailscaleURLDetected(let detectedURL):
                            if tailscaleURL != detectedURL {
                                tailscaleURL = detectedURL
                                appendLog("[ColabOrchestrator] Tailscale Direct URL ready: \(detectedURL.absoluteString)")
                            }
                        case .sessionMetadataDetected(let meta):
                            readinessModeBox.set(meta.mode)
                            switch meta.mode {
                            case .comfyUI:
                                activeSessionMode = .comfyUI
                            case .loraTraining:
                                let base = activeSessionMode.trainingConfig
                                    ?? selectedSessionMode.trainingConfig
                                    ?? LoRATrainingConfig()
                                activeSessionMode = .loraTraining(meta.merged(into: base))
                            }
                        case .trainingPrepared(let report):
                            readinessModeBox.set(.loraTraining)
                            readinessModeBox.markPrepared()
                            trainingStudioPhase = .awaitingConfiguration(report)
                            trainingStudioEnteredAt = Date()
                            probeGate.open()
                        default:
                            break
                        }
                    }
                }
            }

            let probeInterval = readinessPollIntervalSeconds
            let healthProbe = self.healthProbe
            let telemetryHealthURL = telemetryLocalPort.flatMap { URL(string: "http://127.0.0.1:\($0)/health") }
            let outcome = await raceTunnelReadinessOrExit(
                handle: handle,
                localURL: localURL,
                probeInterval: probeInterval,
                attemptTimeout: nil,
                healthProbe: healthProbe,
                probeGate: probeGate,
                readinessModeBox: readinessModeBox,
                telemetryHealthURL: telemetryHealthURL
            )

            if activeInteractiveHandleToken == handleToken {
                activeInteractiveHandle = nil
                activeInteractiveHandleToken = nil
            }
            authReturnState = nil

            guard isCurrentSessionGeneration(expectedGeneration) else {
                streamPair.continuation.finish()
                await consumerTask.value
                await terminateTunnelHandleIfMatches(handle, generation: generation)
                return
            }

            switch outcome {
            case .ready:
                bootStageProfiler.complete()
                bootStageTimings = bootStageProfiler.timings
                lastTotalBootSeconds = bootStageProfiler.totalBootSeconds
                activeLocalURL = localURL
                driveFileService.bindConnection(controlPath: controlPath, driveRootPath: settings.driveDataPath)
                state = .ready(localURL: localURL)
                if activeSessionMode.isTraining,
                   trainingStudioPhase == .inactive || trainingStudioPhase == .preparing {
                    // Reattached to a run already training (the prepared marker is only printed before launch).
                    trainingStudioPhase = .running
                }
                if autoOpenBrowserOnReady && settings.openMode == .externalBrowser {
                    _ = browserOpener.open(preferredWorkspaceURL ?? localURL)
                }
                let telemetryBaseURL: URL = {
                    guard activeSessionMode.isTraining else { return localURL }
                    let port = telemetryLocalPort ?? localPort
                    return URL(string: "http://127.0.0.1:\(port)") ?? localURL
                }()
                startSteadyStateMonitoring(
                    handle: handle,
                    generation: generation,
                    localURL: localURL,
                    telemetryURL: telemetryBaseURL,
                    streamContinuation: streamPair.continuation,
                    consumerTask: consumerTask
                )
                return

            case .exited(let exitCode):
                streamPair.continuation.finish()
                await consumerTask.value
                if activeTunnelGeneration == generation {
                    activeTunnelHandle = nil
                    activeControlPath = nil
                }

                guard isCurrentSessionGeneration(expectedGeneration) else { return }

                if detectedError == .sshConcurrencyLimit429 && retriesUsed < maxBootstrap429Retries {
                    retriesUsed += 1
                    attemptForceSSH = true
                    appendLog("[ColabOrchestrator] Detected HTTP 429 SSH limit; retrying with --force (\(retriesUsed)/\(maxBootstrap429Retries))...")
                    if reconnectCooldownSeconds > 0 {
                        try? await Task.sleep(nanoseconds: UInt64(reconnectCooldownSeconds * 1_000_000_000))
                    }
                    guard isCurrentSessionGeneration(expectedGeneration) else { return }
                    continue
                }

                if let detectedError {
                    state = .error(detectedError)
                } else {
                    state = .error(.bootstrapFailed(detail: "SSH bootstrap tunnel exited with code \(exitCode)"))
                }
                return
            }
        }
    }

    private func startSteadyStateMonitoring(
        handle: any PTYHandleProtocol,
        generation: UInt64,
        localURL: URL,
        telemetryURL: URL? = nil,
        streamContinuation: AsyncStream<String>.Continuation,
        consumerTask: Task<Void, Never>,
        isReconnect: Bool = false
    ) {
        taskBag.cancel(tunnelMonitorTaskID)
        taskBag.cancel(usagePollTaskID)

        telemetryMonitor?.startMonitoring(
            baseURL: telemetryURL ?? localURL,
            onSnapshot: { [weak self] snapshot in
                self?.applyTelemetrySnapshot(snapshot)
            },
            onConsecutiveFailures: { [weak self] count in
                Task { @MainActor [weak self] in
                    await self?.handleTelemetryPollFailure(consecutiveFailures: count)
                }
            }
        )

        if isReconnect && isIdleWatchdogConfigured {
            idleWatchdog?.resume()
            idleWatchdog?.updateLimitMinutes(settings.idleStopMinutes)
        } else {
            configureIdleWatchdog()
        }

        let monitorTask = Task { @MainActor [weak self] in
            let _ = await handle.waitUntilExit()
            streamContinuation.finish()
            await consumerTask.value

            guard !Task.isCancelled, let self else { return }
            guard self.activeTunnelGeneration == generation else { return }
            guard case .ready = self.state else { return }

            if let monitorID = self.tunnelMonitorTaskID {
                self.taskBag.remove(monitorID)
                self.tunnelMonitorTaskID = nil
            }
            self.activeTunnelHandle = nil
            self.appendLog("[ColabOrchestrator] SSH tunnel disconnected unexpectedly; initiating reconnect...")
            await self.handleUnexpectedTunnelDisconnect()
        }
        tunnelMonitorTaskID = taskBag.insert(monitorTask)

        let pollInterval = usagePollIntervalSeconds
        let usageTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.refreshComputeUsage()
            if !isReconnect {
                await self.refreshStorageHealth()
            }
            let intervalNs = UInt64(pollInterval * 1_000_000_000)
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: intervalNs)
                guard !Task.isCancelled else { break }
                await self.refreshComputeUsage()
            }
        }
        usagePollTaskID = taskBag.insert(usageTask)
    }

    private func configureIdleWatchdog() {
        isIdleWatchdogConfigured = true
        idleWatchdog?.configure(
            idleStopMinutes: settings.idleStopMinutes,
            onWarning: { [weak self] remaining in
                self?.appendLog("[ColabOrchestrator] Idle warning: GPU will auto-stop in \(Int(remaining))s.")
            },
            onTimeout: { [weak self] in
                Task { @MainActor [weak self] in
                    await self?.stopSession()
                }
            }
        )
    }

    private func performReconnectSequence(expectedGeneration: UInt64) async {
        telemetryMonitor?.stopMonitoring()
        idleWatchdog?.pause()

        let sessionName = activeSessionName ?? validatedSessionName()
        if resolvedColabBinaryURL == nil {
            refreshPreFlight()
        }
        guard let colabURL = resolvedColabBinaryURL else {
            guard isCurrentSessionGeneration(expectedGeneration) else { return }
            state = .error(.cliMissing)
            return
        }

        for attempt in 1...maxReconnectAttempts {
            guard isCurrentSessionGeneration(expectedGeneration) else { return }

            state = .reconnecting(attempt: attempt, maxAttempts: maxReconnectAttempts)
            appendLog("[ColabOrchestrator] Reconnect attempt \(attempt)/\(maxReconnectAttempts) using --force...")

            // Strictly await full teardown/exit of any prior tunnel BEFORE spawning replacement tunnel.
            await terminateActiveTunnelIfNeeded()
            guard isCurrentSessionGeneration(expectedGeneration) else { return }

            if reconnectCooldownSeconds > 0 {
                try? await Task.sleep(nanoseconds: UInt64(reconnectCooldownSeconds * 1_000_000_000))
            }
            guard isCurrentSessionGeneration(expectedGeneration) else { return }

            let chosenPort: Int?
            if let preferredPreviousPort = activeLocalPort, portProbe.isPortAvailable(preferredPreviousPort) {
                chosenPort = preferredPreviousPort
            } else {
                chosenPort = SSHCommandBuilder.findAvailablePort(in: settings.localPortProbeRange, probe: portProbe)
            }

            guard let localPort = chosenPort else {
                state = .error(.localPortBusy(range: settings.localPortProbeRange))
                return
            }

            let telemetryLocalPort: Int? = {
                guard activeSessionMode.isTraining else { return nil }
                if let prevTelemetry = activeTelemetryLocalPort,
                   prevTelemetry != localPort,
                   portProbe.isPortAvailable(prevTelemetry) {
                    return prevTelemetry
                }
                return SSHCommandBuilder.findSecondaryAvailablePort(
                    in: settings.localPortProbeRange,
                    excluding: localPort,
                    probe: portProbe
                )
            }()

            let localURL = URL(string: "http://127.0.0.1:\(localPort)")!
            let controlPath = SSHCommandBuilder.defaultControlPath(sessionName: sessionName)
            SSHCommandBuilder.removeStaleControlSocket(at: controlPath)
            let authKey = settings.enableTailscaleHybrid ? tailscaleKeyStore.loadAuthKey() : nil
            let remoteCommand = SSHCommandBuilder.buildRemoteBootstrapShellCommand(
                settings: settings,
                tailscaleAuthKey: authKey,
                gpuType: activeGPUConfig.gpuType,
                sessionMode: activeSessionMode
            )
            let sshArgs = SSHCommandBuilder.buildTunnelArguments(
                colabBinaryPath: colabURL.path,
                sessionName: sessionName,
                localPort: localPort,
                remotePort: SSHCommandBuilder.defaultRemotePort,
                controlPath: controlPath,
                forceSSH: true,
                remoteCommand: remoteCommand,
                telemetryLocalPort: telemetryLocalPort
            )

            let streamPair = AsyncStream.makeStream(of: String.self)
            let handle: any PTYHandleProtocol
            do {
                handle = try ptyRunner.spawn(
                    executableURL: SSHCommandBuilder.sshExecutableURL,
                    arguments: sshArgs,
                    environment: nil
                ) { chunk in
                    streamPair.continuation.yield(chunk)
                }
            } catch {
                appendLog("[ColabOrchestrator] Reconnect spawn failed: \(error.localizedDescription)")
                continue
            }

            activeTunnelHandle = handle
            activeControlPath = controlPath
            activeLocalPort = localPort
            activeTelemetryLocalPort = telemetryLocalPort
            activeTunnelGeneration &+= 1
            let generation = activeTunnelGeneration

            var parser = PTYOutputParser(gpuType: activeGPUConfig.gpuType)
            let readinessModeBox = ReadinessModeBox(initialKind: activeSessionMode.kind)
            let consumerTask = Task { @MainActor in
                for await chunk in streamPair.stream {
                    guard isCurrentSessionGeneration(expectedGeneration) else { break }
                    appendLog(chunk)
                    let signals = parser.feed(chunk, phase: .bootstrapping)
                    for signal in signals {
                        switch signal {
                        case .tailscaleURLDetected(let detectedURL):
                            if tailscaleURL != detectedURL {
                                tailscaleURL = detectedURL
                                appendLog("[ColabOrchestrator] Tailscale Direct URL ready: \(detectedURL.absoluteString)")
                            }
                        case .sessionMetadataDetected(let meta):
                            readinessModeBox.set(meta.mode)
                            switch meta.mode {
                            case .comfyUI:
                                activeSessionMode = .comfyUI
                            case .loraTraining:
                                let base = activeSessionMode.trainingConfig
                                    ?? selectedSessionMode.trainingConfig
                                    ?? LoRATrainingConfig()
                                activeSessionMode = .loraTraining(meta.merged(into: base))
                            }
                        case .trainingPrepared(let report):
                            readinessModeBox.set(.loraTraining)
                            readinessModeBox.markPrepared()
                            trainingStudioPhase = .awaitingConfiguration(report)
                            trainingStudioEnteredAt = Date()
                        default:
                            break
                        }
                    }
                }
            }

            let probeInterval = readinessPollIntervalSeconds
            let attemptTimeout = reconnectAttemptTimeoutSeconds
            let healthProbe = self.healthProbe
            let telemetryHealthURL = telemetryLocalPort.flatMap { URL(string: "http://127.0.0.1:\($0)/health") }
            let outcome = await raceTunnelReadinessOrExit(
                handle: handle,
                localURL: localURL,
                probeInterval: probeInterval,
                attemptTimeout: attemptTimeout,
                healthProbe: healthProbe,
                readinessModeBox: readinessModeBox,
                telemetryHealthURL: telemetryHealthURL
            )

            guard isCurrentSessionGeneration(expectedGeneration) else {
                streamPair.continuation.finish()
                await consumerTask.value
                await terminateTunnelHandleIfMatches(handle, generation: generation)
                return
            }

            switch outcome {
            case .ready:
                activeLocalURL = localURL
                driveFileService.bindConnection(controlPath: controlPath, driveRootPath: settings.driveDataPath)
                state = .ready(localURL: localURL)
                if activeSessionMode.isTraining,
                   trainingStudioPhase == .inactive || trainingStudioPhase == .preparing {
                    // Reattached to a run already training (the prepared marker is only printed before launch).
                    trainingStudioPhase = .running
                }
                appendLog("[ColabOrchestrator] Reconnected SSH tunnel cleanly on port \(localPort).")
                let telemetryBaseURL: URL = {
                    guard activeSessionMode.isTraining else { return localURL }
                    let port = telemetryLocalPort ?? localPort
                    return URL(string: "http://127.0.0.1:\(port)") ?? localURL
                }()
                startSteadyStateMonitoring(
                    handle: handle,
                    generation: generation,
                    localURL: localURL,
                    telemetryURL: telemetryBaseURL,
                    streamContinuation: streamPair.continuation,
                    consumerTask: consumerTask,
                    isReconnect: true
                )
                return

            case .exited:
                await terminateActiveTunnelIfNeeded()
                streamPair.continuation.finish()
                await consumerTask.value
                guard isCurrentSessionGeneration(expectedGeneration) else { return }
            }
        }

        await terminateActiveTunnelIfNeeded()
        guard isCurrentSessionGeneration(expectedGeneration) else { return }
        state = .error(.unknown(detail: "Mất kết nối tới ComfyUI sau \(maxReconnectAttempts) lần thử"))
    }

    private func raceTunnelReadinessOrExit(
        handle: any PTYHandleProtocol,
        localURL: URL,
        probeInterval: TimeInterval,
        attemptTimeout: TimeInterval?,
        healthProbe: any LocalHealthProbing,
        probeGate: ReadinessProbeGate? = nil,
        readinessModeBox: ReadinessModeBox? = nil,
        telemetryHealthURL: URL? = nil
    ) async -> TunnelAttemptOutcome {
        let coordinator = TunnelRaceCoordinator()
        activeRaceCoordinator = coordinator
        defer {
            if activeRaceCoordinator === coordinator {
                activeRaceCoordinator = nil
            }
        }
        return await withTaskCancellationHandler {
            await withCheckedContinuation { continuation in
                coordinator.attach(continuation: continuation)
                let exitTask = Task.detached {
                    let code = await handle.waitUntilExit()
                    coordinator.resumeOnce(with: .exited(code))
                }
                let probeTask = Task.detached {
                    if let probeGate {
                        await probeGate.waitUntilOpen()
                        if Task.isCancelled { return }
                    }
                    let deadline = attemptTimeout.map { Date().addingTimeInterval($0) }
                    while !Task.isCancelled {
                        if readinessModeBox?.get() == .loraTraining, readinessModeBox?.prepared() == true {
                            // `prepare-training` finished and printed the setup marker; nothing serves 8188 yet.
                            coordinator.resumeOnce(with: .ready)
                            return
                        }
                        if let deadline, Date() >= deadline {
                            coordinator.resumeOnce(with: .exited(-1))
                            return
                        }
                        try? await Task.sleep(nanoseconds: UInt64(probeInterval * 1_000_000_000))
                        if Task.isCancelled { return }
                        let isReady: Bool
                        if readinessModeBox?.get() == .loraTraining {
                            let webReady = await healthProbe.isWebSurfaceReady(at: localURL)
                            if webReady {
                                isReady = true
                            } else if let telemetryHealthURL {
                                isReady = await healthProbe.isWebSurfaceReady(at: telemetryHealthURL)
                            } else {
                                isReady = false
                            }
                        } else {
                            isReady = await healthProbe.isComfyUIReady(at: localURL)
                        }
                        if isReady {
                            coordinator.resumeOnce(with: .ready)
                            return
                        }
                    }
                }
                coordinator.register(exitTask)
                coordinator.register(probeTask)
            }
        } onCancel: {
            coordinator.cancel()
        }
    }

    private func terminateTunnelHandleIfMatches(_ handle: any PTYHandleProtocol, generation: UInt64) async {
        var pathToRemove: String?
        if activeTunnelGeneration == generation {
            activeTunnelGeneration &+= 1
            activeTunnelHandle = nil
            pathToRemove = activeControlPath
            activeControlPath = nil
        }
        await handle.terminateGracefully(timeout: 3.0)
        SSHCommandBuilder.removeStaleControlSocket(at: pathToRemove)
    }

    func terminateActiveTunnelIfNeeded() async {
        driveFileService.clearConnection()
        taskBag.cancel(tunnelMonitorTaskID)
        tunnelMonitorTaskID = nil
        activeTunnelGeneration &+= 1
        let previousControlPath = activeControlPath
        activeControlPath = nil

        if let handle = activeTunnelHandle {
            activeTunnelHandle = nil
            await handle.terminateGracefully(timeout: 3.0)
        }
        SSHCommandBuilder.removeStaleControlSocket(at: previousControlPath)
    }

    func cancelAuxiliaryTasks() {
        taskBag.cancelAll()
        tunnelMonitorTaskID = nil
        driveTimeoutTaskID = nil
        usagePollTaskID = nil
        trainingAutoStopTaskID = nil
        activeRaceCoordinator?.cancel()
        activeRaceCoordinator = nil
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectTaskToken = nil
    }

    func appendLog(_ rawText: String, secrets: [String] = []) {
        let cleaned = PTYOutputParser.stripANSI(rawText)
        let redacted = SSHCommandBuilder.redactedLogPreview(cleaned, secrets: secrets)
        let lines = redacted.split(whereSeparator: \.isNewline).map(String.init)
        guard !lines.isEmpty else { return }
        logs.append(contentsOf: lines)
        var addedEntries: [LogEntry] = []
        addedEntries.reserveCapacity(lines.count)
        for line in lines {
            nextLogEntryID &+= 1
            addedEntries.append(LogEntry(id: nextLogEntryID, text: line))
        }
        logEntries.append(contentsOf: addedEntries)
        if logs.count > maxLogEntries {
            logs.removeFirst(logs.count - maxLogEntries)
        }
        if logEntries.count > maxLogEntries {
            logEntries.removeFirst(logEntries.count - maxLogEntries)
        }
    }
}
