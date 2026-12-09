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

/// Probes local HTTP `/system_stats` over the SSH port forward during bootstrap and reconnect.
public protocol LocalHealthProbing: Sendable {
    func isComfyUIReady(at baseURL: URL) async -> Bool
}

/// Default `URLSession` probe against `GET <baseURL>/system_stats`.
public struct URLSessionHealthProbe: LocalHealthProbing, Sendable {
    public let timeoutSeconds: TimeInterval

    public init(timeoutSeconds: TimeInterval = 2.0) {
        self.timeoutSeconds = timeoutSeconds
    }

    public func isComfyUIReady(at baseURL: URL) async -> Bool {
        let statsURL = baseURL.appendingPathComponent("system_stats")
        var request = URLRequest(url: statsURL)
        request.httpMethod = "GET"
        request.timeoutInterval = timeoutSeconds

        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = timeoutSeconds
        config.timeoutIntervalForResource = timeoutSeconds
        let session = URLSession(configuration: config)
        defer { session.invalidateAndCancel() }

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, http.statusCode == 200 else {
                return false
            }
            let parsed = try JSONSerialization.jsonObject(with: data, options: [])
            return parsed is [String: Any]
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

/// Task 8 telemetry monitoring interface consumed by `ColabOrchestrator`.
@MainActor
public protocol TelemetryMonitoring: AnyObject {
    func startMonitoring(
        baseURL: URL,
        onSnapshot: @escaping @MainActor (TelemetrySnapshot) -> Void,
        onConsecutiveFailures: @escaping @MainActor (Int) -> Void
    )
    func stopMonitoring()
}

/// Task 8 idle watchdog interface consumed by `ColabOrchestrator`.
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

enum CommandTimeoutError: Error, Sendable {
    case timedOut(TimeInterval)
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
        try await withCheckedThrowingContinuation { continuation in
            let gate = OnceContinuationGate(continuation)

            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let result = try commandRunner.run(
                        executableURL: executableURL,
                        arguments: arguments,
                        environment: environment
                    )
                    gate.resumeOnce(with: .success(result))
                } catch {
                    gate.resumeOnce(with: .failure(error))
                }
            }

            if timeoutSeconds > 0 {
                let delayNs = UInt64(timeoutSeconds * 1_000_000_000)
                DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + .nanoseconds(Int(min(delayNs, UInt64(Int.max))))) {
                    gate.resumeOnce(with: .failure(CommandTimeoutError.timedOut(timeoutSeconds)))
                }
            }
        }
    }
}

private final class TaskBag: @unchecked Sendable {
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
    @Published public private(set) var state: AppState = .idle
    @Published public private(set) var authStatus: ColabAuthStatus = .unknown
    @Published public private(set) var computeUsage: ColabComputeUsage?
    @Published public private(set) var savedAccounts: [SavedColabAccount] = []
    @Published public private(set) var isSigningIn: Bool = false
    @Published public private(set) var isSwitchingAccount: Bool = false
    @Published public private(set) var accountActionError: String?
    @Published public private(set) var logs: [String] = []
    @Published public private(set) var telemetry: TelemetrySnapshot?
    @Published public private(set) var existingSessions: [ColabSessionRecord] = []
    @Published public private(set) var stoppingExistingSessionID: String?
    @Published public private(set) var isStoppingAllSessions: Bool = false
    @Published public private(set) var lastStopVerification: StopVerificationResult?
    @Published public private(set) var activeSessionName: String?
    @Published public private(set) var hasActiveRemoteRuntime: Bool = false
    @Published public private(set) var activeLocalPort: Int?
    @Published public private(set) var activeLocalURL: URL?
    @Published public private(set) var tailscaleURL: URL?
    @Published public private(set) var hasTailscaleAuthKey: Bool = false
    @Published public private(set) var preFlightReport: PreFlightReport?
    @Published public private(set) var isDownloadingModel: Bool = false
    @Published public private(set) var modelDownloadStatus: String?
    @Published public private(set) var modelDownloadLogs: [String] = []
    @Published public var settings: AppSettings

    /// True whenever a remote VM may still be running and incurring Compute Units, including mid-session errors.
    public var canForceStopRemoteRuntime: Bool {
        hasActiveRemoteRuntime || state.hasRemoteRuntime
    }

    private let preFlightService: PreFlightService
    private let ptyRunner: any PTYRunning
    private let commandRunner: any PreFlightCommandRunning
    private let portProbe: any PortProbing
    private let sessionDiscovery: any SessionDiscovering
    private let authService: any ColabAuthServicing
    private let accountVault: any ColabAccountVaulting
    private let accountStore: any SavedAccountStoring
    private let tailscaleKeyStore: any TailscaleAuthKeyStoring
    private let healthProbe: any LocalHealthProbing
    private let browserOpener: any BrowserOpening
    private var telemetryMonitor: (any TelemetryMonitoring)?
    private var idleWatchdog: (any IdleWatchdogMonitoring)?

    private let reconnectCooldownSeconds: TimeInterval
    private let reconnectAttemptTimeoutSeconds: TimeInterval
    private let driveAuthTimeoutSeconds: TimeInterval
    private let readinessPollIntervalSeconds: TimeInterval
    private let stopTimeoutSeconds: TimeInterval
    private let maxReconnectAttempts: Int
    private let maxBootstrap429Retries: Int
    private let autoOpenBrowserOnReady: Bool
    private let maxLogEntries: Int
    private let usagePollIntervalSeconds: TimeInterval

    private var resolvedColabBinaryURL: URL?
    private var activeInteractiveHandle: (any PTYHandleProtocol)?
    private var activeInteractiveHandleToken: UUID?
    private var activeTunnelHandle: (any PTYHandleProtocol)?
    private var activeTunnelGeneration: UInt64 = 0
    private var activeControlPath: String?
    private var activeDownloadHandle: (any PTYHandleProtocol)?
    private var activeDownloadToken: UUID?
    private var cancelledDownloadTokens: Set<UUID> = []
    private var sessionGeneration: UInt64 = 0
    private var activeOperationToken: UUID?
    private var activeGPUConfig: GPUConfig = .default
    private var authReturnState: AppState?

    private let taskBag = TaskBag()
    private var tunnelMonitorTaskID: UUID?
    private var driveTimeoutTaskID: UUID?
    private var usagePollTaskID: UUID?
    private var pendingRollbackAccountEmail: String?
    private var reconnectTask: Task<Void, Never>?
    private var reconnectTaskToken: UUID?
    private var activeStopTask: Task<Void, Never>?
    private var activeStopTaskToken: UUID?
    private var activeRaceCoordinator: TunnelRaceCoordinator?
    private var didTriggerDriveTimeout = false
    private var isIdleWatchdogConfigured = false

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
        usagePollIntervalSeconds: TimeInterval = 60.0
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
    }

    public func openComfyUIInBrowser() {
        guard let targetURL = preferredWorkspaceURL ?? activeLocalURL else { return }
        _ = browserOpener.open(targetURL)
    }

    /// Refreshes Google Colab CLI authentication status via Keychain metadata and `colab whoami`.
    public func refreshAuthStatus() async {
        refreshPreFlight()
        guard let colabURL = resolvedColabBinaryURL else {
            authStatus = .signedOut
            computeUsage = nil
            return
        }
        authStatus = .checking
        let resolvedStatus = await authService.checkAuthStatus(colabBinaryURL: colabURL)
        authStatus = resolvedStatus

        switch resolvedStatus {
        case .signedIn(let email, let provider, _, _):
            await finalizeSignedInStatus(email: email, provider: provider, colabURL: colabURL)
        case .signedOut:
            computeUsage = nil
        case .error, .unknown, .checking:
            break
        }
    }

    /// Refreshes Compute Units balance, hourly burn rate, and active assignments from `colab usage`.
    public func refreshComputeUsage() async {
        guard authStatus.isSignedIn else {
            computeUsage = nil
            return
        }
        if resolvedColabBinaryURL == nil {
            refreshPreFlight()
        }
        guard let colabURL = resolvedColabBinaryURL else { return }
        if let usage = await authService.fetchComputeUsage(colabBinaryURL: colabURL) {
            computeUsage = usage
            if case .signedIn(let email, let provider, _, _) = authStatus {
                upsertSavedAccount(email: email, provider: provider, usage: usage)
            }
        }
    }

    /// Switches the active `colab-cli` Keychain token and `sessions.json` to another saved Colab account.
    public func switchToAccount(_ account: SavedColabAccount) async {
        accountActionError = nil
        guard !canForceStopRemoteRuntime,
              !state.isActiveSession,
              state != .preFlight,
              !isSigningIn,
              !isSwitchingAccount,
              activeStopTask == nil else {
            accountActionError = AppStrings.text(.accountSwitchBlockedBySession, language: settings.language)
            appendLog("[ColabOrchestrator] Cannot switch accounts while a runtime or sign-in operation is active.")
            return
        }

        if let currentEmail = authStatus.email,
           currentEmail.caseInsensitiveCompare(account.email) == .orderedSame {
            await refreshAuthStatus()
            await checkExistingSessions()
            return
        }

        refreshPreFlight()
        guard let colabURL = resolvedColabBinaryURL else {
            accountActionError = AppError.cliMissing.localizedMessage(language: settings.language)
            state = .error(.cliMissing)
            return
        }

        isSwitchingAccount = true
        defer { isSwitchingAccount = false }

        if let currentEmail = authStatus.email {
            do {
                try await accountVault.saveActiveToken(forEmail: currentEmail, colabBinaryURL: colabURL)
                try accountVault.stashActiveSessionsFile(forEmail: currentEmail)
            } catch {
                appendLog("[ColabOrchestrator] Warning saving current account '\(currentEmail)' before swap: \(error.localizedDescription)")
            }
        }

        do {
            try await accountVault.restoreToken(forEmail: account.email, colabBinaryURL: colabURL)
            try accountVault.restoreSessionsFile(forEmail: account.email)
        } catch {
            accountActionError = error.localizedDescription
            appendLog("[ColabOrchestrator] Account swap to '\(account.email)' failed: \(error.localizedDescription)")
            return
        }

        await refreshAuthStatus()
        await checkExistingSessions()

        if !authStatus.isSignedIn {
            accountActionError = AppStrings.text(.accountSwitchExpiredHint, language: settings.language)
        } else {
            appendLog("[ColabOrchestrator] Switched active Google Colab account to \(authStatus.email ?? account.email).")
        }
    }

    /// Snapshots any signed-in account cleanly and initiates Google OAuth sign-in for another account.
    public func addAnotherAccount() async {
        accountActionError = nil
        guard !canForceStopRemoteRuntime,
              !state.isActiveSession,
              state != .preFlight,
              !isSigningIn,
              !isSwitchingAccount,
              activeStopTask == nil else {
            accountActionError = AppStrings.text(.accountSwitchBlockedBySession, language: settings.language)
            return
        }

        refreshPreFlight()
        guard let colabURL = resolvedColabBinaryURL else {
            accountActionError = AppError.cliMissing.localizedMessage(language: settings.language)
            state = .error(.cliMissing)
            return
        }

        isSwitchingAccount = true
        if let currentEmail = authStatus.email {
            do {
                try await accountVault.saveActiveToken(forEmail: currentEmail, colabBinaryURL: colabURL)
                try accountVault.stashActiveSessionsFile(forEmail: currentEmail)
                pendingRollbackAccountEmail = currentEmail
                try await authService.signOut(colabBinaryURL: colabURL)
                try accountVault.clearActiveSessionsFile()
                authStatus = .signedOut
                computeUsage = nil
                existingSessions = []
            } catch {
                pendingRollbackAccountEmail = nil
                isSwitchingAccount = false
                accountActionError = error.localizedDescription
                appendLog("[ColabOrchestrator] Failed preparing add-account slot: \(error.localizedDescription)")
                return
            }
        }
        isSwitchingAccount = false

        await signInToColab()
    }

    /// Removes a saved account snapshot from Keychain vault and local metadata (signing out if currently active).
    public func removeSavedAccount(_ account: SavedColabAccount) async {
        accountActionError = nil
        let isCurrent = authStatus.email?.caseInsensitiveCompare(account.email) == .orderedSame
        if isCurrent && (canForceStopRemoteRuntime || state.isActiveSession || state == .preFlight || isSigningIn) {
            accountActionError = AppStrings.text(.accountSwitchBlockedBySession, language: settings.language)
            return
        }

        refreshPreFlight()
        if let colabURL = resolvedColabBinaryURL {
            do {
                try await accountVault.deleteToken(forEmail: account.email, colabBinaryURL: colabURL)
            } catch {
                appendLog("[ColabOrchestrator] Warning deleting vault token for '\(account.email)': \(error.localizedDescription)")
            }
            if isCurrent {
                try? await authService.signOut(colabBinaryURL: colabURL)
            }
        }

        accountVault.removeStashedSessionsFile(forEmail: account.email)
        savedAccounts.removeAll { $0.id == account.id }
        accountStore.saveAccounts(savedAccounts)

        if isCurrent {
            try? accountVault.clearActiveSessionsFile()
            authStatus = .signedOut
            computeUsage = nil
            existingSessions = []
        }
        appendLog("[ColabOrchestrator] Removed saved account '\(account.email)'.")
    }

    /// Runs interactive `colab whoami` to let the user authenticate Google Colab without provisioning a GPU VM.
    public func signInToColab() async {
        accountActionError = nil
        guard !isSigningIn,
              !isSwitchingAccount,
              activeOperationToken == nil,
              stoppingExistingSessionID == nil,
              !state.isActiveSession,
              state != .preFlight,
              activeStopTask == nil else {
            appendLog("[ColabOrchestrator] Ignoring signInToColab because another lifecycle operation is already active.")
            return
        }

        refreshPreFlight()
        guard let colabURL = resolvedColabBinaryURL else {
            authStatus = .signedOut
            state = .error(.cliMissing)
            return
        }

        let opToken = UUID()
        activeOperationToken = opToken
        sessionGeneration &+= 1
        let expectedGeneration = sessionGeneration
        isSigningIn = true
        authStatus = .checking
        authReturnState = .idle

        defer {
            if activeOperationToken == opToken {
                activeOperationToken = nil
            }
            isSigningIn = false
            if authReturnState == .idle && sessionGeneration == expectedGeneration {
                authReturnState = nil
            }
        }

        let handleToken = UUID()
        let streamPair = AsyncStream.makeStream(of: String.self)
        let handle: any PTYHandleProtocol
        do {
            handle = try ptyRunner.spawn(
                executableURL: colabURL,
                arguments: ["whoami"],
                environment: nil
            ) { chunk in
                streamPair.continuation.yield(chunk)
            }
        } catch {
            authStatus = .error(error.localizedDescription)
            state = .error(.colabAuthFailed(detail: error.localizedDescription))
            return
        }

        activeInteractiveHandle = handle
        activeInteractiveHandleToken = handleToken
        appendLog("[ColabOrchestrator] Starting interactive Google Colab sign-in (`colab whoami`)...")

        let consumerTask = Task { @MainActor [weak self] in
            guard let self else { return }
            var parser = PTYOutputParser()
            var openedURLs = Set<URL>()
            for await chunk in streamPair.stream {
                guard self.sessionGeneration == expectedGeneration else { break }
                let cleaned = PTYOutputParser.stripANSI(chunk)
                if !cleaned.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    self.appendLog(cleaned)
                }
                let events = parser.feed(chunk, phase: .provisioning)
                for event in events {
                    switch event {
                    case .colabAuthRequired(let authURL):
                        if openedURLs.insert(authURL).inserted,
                           PTYOutputParser.shouldAutoOpenBrowser(for: .provisioning, output: chunk) {
                            _ = self.browserOpener.open(authURL)
                        }
                        self.authReturnState = .idle
                        self.state = .waitingForColabAuth(authURL: authURL)
                    case .errorDetected(let appError):
                        self.state = .error(appError)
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

        guard !Task.isCancelled, sessionGeneration == expectedGeneration else {
            if case .waitingForColabAuth = state {
                state = .idle
            }
            return
        }

        authReturnState = nil
        if case .waitingForColabAuth = state {
            state = .idle
        }

        if activeOperationToken == opToken {
            activeOperationToken = nil
        }

        let updatedStatus = await authService.checkAuthStatus(colabBinaryURL: colabURL)
        guard sessionGeneration == expectedGeneration else { return }
        authStatus = updatedStatus

        if case .signedIn(let email, let provider, _, _) = updatedStatus {
            pendingRollbackAccountEmail = nil
            await finalizeSignedInStatus(email: email, provider: provider, colabURL: colabURL)
            await checkExistingSessions()
            appendLog("[ColabOrchestrator] Signed in to Google Colab as \(email).")
        } else {
            computeUsage = nil
            if let rollbackEmail = pendingRollbackAccountEmail {
                pendingRollbackAccountEmail = nil
                await restoreRollbackAccount(email: rollbackEmail, colabURL: colabURL)
            } else if exitCode != 0, case .idle = state {
                state = .error(.colabAuthFailed(detail: "colab whoami exited with code \(exitCode)"))
            }
        }
    }

    /// Cancels an active interactive Google Colab sign-in without disturbing other state.
    public func cancelColabSignIn() async {
        guard isSigningIn else { return }
        let rollbackEmail = pendingRollbackAccountEmail
        pendingRollbackAccountEmail = nil
        sessionGeneration &+= 1
        activeOperationToken = nil
        authReturnState = nil
        let handle = activeInteractiveHandle
        activeInteractiveHandle = nil
        activeInteractiveHandleToken = nil
        isSigningIn = false
        if case .waitingForColabAuth = state {
            state = .idle
        }
        if let handle {
            await handle.terminateGracefully(timeout: 2.0)
        }
        if let rollbackEmail {
            if resolvedColabBinaryURL == nil {
                refreshPreFlight()
            }
            if let colabURL = resolvedColabBinaryURL {
                await restoreRollbackAccount(email: rollbackEmail, colabURL: colabURL)
                return
            }
        }
        await refreshAuthStatus()
    }

    /// Signs out of the local `colab-cli` session (`colab logout`).
    public func signOutOfColab() async {
        accountActionError = nil
        guard !isSigningIn,
              !isSwitchingAccount,
              activeOperationToken == nil,
              stoppingExistingSessionID == nil,
              !canForceStopRemoteRuntime,
              !state.isActiveSession,
              state != .preFlight,
              activeStopTask == nil else {
            appendLog("[ColabOrchestrator] Ignoring signOutOfColab while a session or sign-in is active.")
            return
        }

        refreshPreFlight()
        guard let colabURL = resolvedColabBinaryURL else {
            authStatus = .signedOut
            computeUsage = nil
            existingSessions = []
            return
        }

        if let currentEmail = authStatus.email {
            try? await accountVault.saveActiveToken(forEmail: currentEmail, colabBinaryURL: colabURL)
            try? accountVault.stashActiveSessionsFile(forEmail: currentEmail)
        }

        do {
            try await authService.signOut(colabBinaryURL: colabURL)
            try? accountVault.clearActiveSessionsFile()
            authStatus = .signedOut
            computeUsage = nil
            existingSessions = []
            appendLog("[ColabOrchestrator] Signed out of Google Colab CLI.")
        } catch {
            authStatus = .error(error.localizedDescription)
            accountActionError = error.localizedDescription
            appendLog("[ColabOrchestrator] Sign-out failed: \(error.localizedDescription)")
        }
    }

    private func finalizeSignedInStatus(email: String, provider: String, colabURL: URL) async {
        let structuredUsage = await authService.fetchComputeUsage(colabBinaryURL: colabURL)
        computeUsage = structuredUsage
        do {
            try await accountVault.saveActiveToken(forEmail: email, colabBinaryURL: colabURL)
        } catch {
            appendLog("[ColabOrchestrator] Could not save token snapshot for '\(email)': \(error.localizedDescription)")
        }
        upsertSavedAccount(email: email, provider: provider, usage: structuredUsage)
    }

    private func restoreRollbackAccount(email: String, colabURL: URL) async {
        do {
            try await accountVault.restoreToken(forEmail: email, colabBinaryURL: colabURL)
            try accountVault.restoreSessionsFile(forEmail: email)
            await refreshAuthStatus()
            await checkExistingSessions()
        } catch {
            appendLog("[ColabOrchestrator] Could not restore prior account '\(email)' after cancel: \(error.localizedDescription)")
            await refreshAuthStatus()
        }
    }

    private func upsertSavedAccount(email: String, provider: String, usage: ColabComputeUsage?) {
        let normalizedID = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let previous = savedAccounts.first { $0.id == normalizedID }
        let updated = SavedColabAccount(
            email: email,
            provider: provider,
            lastUsedAt: Date(),
            lastBalance: usage?.balance ?? previous?.lastBalance,
            lastUsageRatePerHour: usage?.usageRatePerHour ?? previous?.lastUsageRatePerHour,
            lastActiveAssignments: usage?.activeAssignments ?? previous?.lastActiveAssignments
        )
        savedAccounts.removeAll { $0.id == normalizedID }
        savedAccounts.insert(updated, at: 0)
        savedAccounts.sort { $0.lastUsedAt > $1.lastUsedAt }
        accountStore.saveAccounts(savedAccounts)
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
    public func startSession(gpu config: GPUConfig = .default) async {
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

        activeGPUConfig = config
        authReturnState = nil
        lastStopVerification = nil
        tailscaleURL = nil
        let targetSessionName = validatedSessionName()

        state = .preFlight
        // Ensure no stale local tunnel remains before starting a fresh session.
        await terminateActiveTunnelIfNeeded()
        guard isCurrentSessionGeneration(expectedGeneration) else { return }

        guard let colabURL = preparePreFlightEnvironment() else {
            return
        }

        appendLog("[ColabOrchestrator] Provisioning session '\(targetSessionName)' with GPU \(config.gpuType.rawValue)\(config.highMem ? " (High-RAM)" : "")...")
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

        guard let colabURL = preparePreFlightEnvironment() else {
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
        tailscaleURL = nil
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

    /// Terminates active SSH/PTY handles, halts telemetry, and stops the remote Colab runtime via `colab stop -s`.
    public func stopSession() async {
        // Synchronously invalidate any active lifecycle operation and transition to stopping before Task scheduling.
        sessionGeneration &+= 1
        activeOperationToken = nil
        stoppingExistingSessionID = nil
        authReturnState = nil

        if let existingStopTask = activeStopTask {
            await existingStopTask.value
            return
        }

        await beginCoalescedStop()
    }

    /// Stops a discovered existing session (used by the Re-attach banner) without disrupting unrelated active state.
    public func stopExistingSession(_ record: ColabSessionRecord) async {
        if record.id == activeSessionName && canForceStopRemoteRuntime {
            await stopSession()
            return
        }

        guard activeOperationToken == nil,
              stoppingExistingSessionID == nil,
              !isStoppingAllSessions,
              !state.isActiveSession,
              state != .preFlight,
              activeStopTask == nil else {
            appendLog("[ColabOrchestrator] Ignoring stopExistingSession because a session lifecycle operation is already active.")
            return
        }

        let opToken = UUID()
        let expectedGeneration = sessionGeneration
        activeOperationToken = opToken
        stoppingExistingSessionID = record.id
        defer {
            if activeOperationToken == opToken {
                activeOperationToken = nil
            }
            if stoppingExistingSessionID == record.id {
                stoppingExistingSessionID = nil
            }
        }

        if resolvedColabBinaryURL == nil {
            refreshPreFlight()
        }
        guard let colabURL = resolvedColabBinaryURL else {
            if activeOperationToken == opToken && sessionGeneration == expectedGeneration {
                state = .error(.cliMissing)
            }
            return
        }

        let stopTarget = record.stopIdentifier
        appendLog("[ColabOrchestrator] Stopping discovered Colab session '\(record.id)' (target: '\(stopTarget)')...")
        do {
            let result = try await CommandTimeoutExecutor.run(
                commandRunner: commandRunner,
                executableURL: colabURL,
                arguments: ["stop", "-s", stopTarget],
                environment: nil,
                timeoutSeconds: stopTimeoutSeconds
            )
            guard !Task.isCancelled,
                  activeOperationToken == opToken,
                  sessionGeneration == expectedGeneration else {
                return
            }

            let combined = PTYOutputParser.stripANSI(result.stdout + "\n" + result.stderr)
            let lower = combined.lowercased()
            let alreadyGone = lower.contains("not found") || lower.contains("no active session")

            guard result.exitCode == 0 || alreadyGone else {
                let detail = combined.trimmingCharacters(in: .whitespacesAndNewlines)
                let message = detail.isEmpty ? "exit code \(result.exitCode)" : detail
                state = .error(.unknown(detail: "colab stop failed: \(message)"))
                return
            }

            existingSessions.removeAll { $0.id == record.id || $0.stopIdentifier == stopTarget }
            await refreshComputeUsage()
            appendLog("[ColabOrchestrator] Stopped existing session '\(record.id)'.")
        } catch {
            guard !Task.isCancelled,
                  activeOperationToken == opToken,
                  sessionGeneration == expectedGeneration else {
                return
            }
            state = .error(.unknown(detail: "colab stop failed: \(error.localizedDescription)"))
        }
    }

    /// Terminates every active/orphaned Colab session (`colab stop --all` + unassign) and verifies zero runtimes remain.
    public func stopAllSessions() async {
        guard !isStoppingAllSessions else { return }
        isStoppingAllSessions = true
        defer { isStoppingAllSessions = false }

        sessionGeneration &+= 1
        let expectedGeneration = sessionGeneration
        activeOperationToken = nil
        stoppingExistingSessionID = nil
        authReturnState = nil
        lastStopVerification = nil

        if let existingStopTask = activeStopTask {
            await existingStopTask.value
            guard !Task.isCancelled, sessionGeneration == expectedGeneration else { return }
        }

        state = .stopping
        cancelAuxiliaryTasks()
        telemetryMonitor?.stopMonitoring()
        idleWatchdog?.reset()
        isIdleWatchdogConfigured = false

        await teardownLocalHandles()
        guard !Task.isCancelled, sessionGeneration == expectedGeneration else { return }

        if resolvedColabBinaryURL == nil {
            refreshPreFlight()
        }
        guard let colabURL = resolvedColabBinaryURL else {
            lastStopVerification = .unverified(
                detail: AppError.cliMissing.localizedMessage(language: settings.language),
                verifiedAt: Date()
            )
            state = .error(.cliMissing)
            return
        }

        appendLog("[ColabOrchestrator] Stopping & deleting all Colab sessions and server assignments...")

        var discoveredBeforeStop = existingSessions
        if let freshlyDiscovered = try? await sessionDiscovery.discoverSessions(colabBinaryURL: colabURL) {
            var seen = Set(freshlyDiscovered.map(\.stopIdentifier))
            discoveredBeforeStop = freshlyDiscovered
            for item in existingSessions where !seen.contains(item.stopIdentifier) {
                discoveredBeforeStop.append(item)
                seen.insert(item.stopIdentifier)
            }
        }
        guard !Task.isCancelled, sessionGeneration == expectedGeneration else { return }

        var firstFatalError: AppError?
        var firstFatalDetail: String?
        var stopAllSucceeded = false
        var attemptedTargets = Set(discoveredBeforeStop.map(\.stopIdentifier))
        if let activeName = activeSessionName, !activeName.isEmpty {
            attemptedTargets.insert(activeName)
        }

        do {
            let stopAllResult = try await CommandTimeoutExecutor.run(
                commandRunner: commandRunner,
                executableURL: colabURL,
                arguments: ["stop", "--all"],
                environment: nil,
                timeoutSeconds: stopTimeoutSeconds
            )
            let combined = PTYOutputParser.stripANSI(stopAllResult.stdout + "\n" + stopAllResult.stderr)
            let lower = combined.lowercased()
            let noneActive = lower.contains("no active session") || lower.contains("not found")
            if stopAllResult.exitCode == 0 || noneActive {
                stopAllSucceeded = true
            } else {
                let detail = combined.trimmingCharacters(in: .whitespacesAndNewlines)
                let message = detail.isEmpty ? "exit code \(stopAllResult.exitCode)" : detail
                firstFatalDetail = message
                firstFatalError = ColabAuthService.containsAuthPromptOrSignedOutMarker(lower)
                    ? .colabAuthFailed(detail: message)
                    : .unknown(detail: "colab stop --all failed: \(message)")
            }
        } catch {
            firstFatalDetail = error.localizedDescription
            firstFatalError = .unknown(detail: "colab stop --all failed: \(error.localizedDescription)")
        }

        guard !Task.isCancelled, sessionGeneration == expectedGeneration else { return }

        // `colab stop --all` skips server-side orphaned `[?]` assignments; also fall back to per-session `stop -s` if `--all` failed.
        var individualTargets: [String] = []
        var seenIndividual = Set<String>()
        for record in discoveredBeforeStop where record.isOrphaned || !stopAllSucceeded {
            let target = record.stopIdentifier
            if !target.isEmpty && seenIndividual.insert(target).inserted {
                individualTargets.append(target)
            }
        }
        if !stopAllSucceeded, let activeName = activeSessionName, !activeName.isEmpty,
           seenIndividual.insert(activeName).inserted {
            individualTargets.append(activeName)
        }

        for target in individualTargets {
            appendLog("[ColabOrchestrator] Terminating server assignment '\(target)' via colab stop -s...")
            do {
                let singleResult = try await CommandTimeoutExecutor.run(
                    commandRunner: commandRunner,
                    executableURL: colabURL,
                    arguments: ["stop", "-s", target],
                    environment: nil,
                    timeoutSeconds: stopTimeoutSeconds
                )
                let combined = PTYOutputParser.stripANSI(singleResult.stdout + "\n" + singleResult.stderr)
                let lower = combined.lowercased()
                let alreadyGone = lower.contains("not found") || lower.contains("no active session")
                if singleResult.exitCode != 0 && !alreadyGone && firstFatalError == nil {
                    let detail = combined.trimmingCharacters(in: .whitespacesAndNewlines)
                    let message = detail.isEmpty ? "exit code \(singleResult.exitCode)" : detail
                    firstFatalDetail = message
                    firstFatalError = ColabAuthService.containsAuthPromptOrSignedOutMarker(lower)
                        ? .colabAuthFailed(detail: message)
                        : .unknown(detail: "colab stop -s \(target) failed: \(message)")
                }
            } catch {
                if firstFatalError == nil {
                    firstFatalDetail = error.localizedDescription
                    firstFatalError = .unknown(detail: "colab stop -s \(target) failed: \(error.localizedDescription)")
                }
            }
        }

        guard !Task.isCancelled, sessionGeneration == expectedGeneration else { return }

        await finalizePostStopAudit(
            colabURL: colabURL,
            attemptedCount: max(attemptedTargets.count, 1),
            teardownError: firstFatalError,
            teardownErrorDetail: firstFatalDetail,
            clearLocalRuntimeState: true
        )
    }

    /// Re-queries `colab sessions` and `colab usage` to verify whether zero Colab runtimes remain active.
    public func verifyNoActiveSessions() async {
        guard !isStoppingAllSessions,
              stoppingExistingSessionID == nil,
              !state.isActiveSession,
              state != .preFlight,
              activeStopTask == nil else {
            return
        }

        refreshPreFlight()
        guard let colabURL = resolvedColabBinaryURL else {
            lastStopVerification = .unverified(
                detail: AppError.cliMissing.localizedMessage(language: settings.language),
                verifiedAt: Date()
            )
            return
        }

        await finalizePostStopAudit(
            colabURL: colabURL,
            attemptedCount: 0,
            teardownError: nil,
            teardownErrorDetail: nil,
            clearLocalRuntimeState: false
        )
    }

    /// Dismisses the post-stop audit verification banner in UI.
    public func dismissStopVerification() {
        lastStopVerification = nil
    }

    private func finalizePostStopAudit(
        colabURL: URL,
        attemptedCount: Int,
        teardownError: AppError?,
        teardownErrorDetail: String?,
        clearLocalRuntimeState: Bool
    ) async {
        var discoveryError: String?
        var remaining: [ColabSessionRecord] = []
        do {
            remaining = try await sessionDiscovery.discoverSessions(colabBinaryURL: colabURL)
        } catch {
            discoveryError = error.localizedDescription
        }

        var refreshedUsage: ColabComputeUsage?
        if authStatus != .signedOut {
            refreshedUsage = await authService.fetchComputeUsage(colabBinaryURL: colabURL)
            if let refreshedUsage {
                computeUsage = refreshedUsage
                if case .signedIn(let email, let provider, _, _) = authStatus {
                    upsertSavedAccount(email: email, provider: provider, usage: refreshedUsage)
                }
            }
        }

        if clearLocalRuntimeState {
            activeSessionName = nil
            activeLocalPort = nil
            activeLocalURL = nil
            tailscaleURL = nil
            telemetry = nil
        }

        if discoveryError == nil {
            existingSessions = remaining
            if clearLocalRuntimeState {
                hasActiveRemoteRuntime = !remaining.isEmpty
            }
        } else if clearLocalRuntimeState {
            hasActiveRemoteRuntime = (teardownError != nil)
        }

        let usageAssignments = refreshedUsage?.activeAssignments ?? 0
        let observedRemainingCount = discoveryError == nil ? remaining.count : existingSessions.count
        let totalRemaining = max(observedRemainingCount, usageAssignments)
        let now = Date()

        if let discoveryError {
            lastStopVerification = .unverified(detail: discoveryError, verifiedAt: now)
            if clearLocalRuntimeState {
                state = teardownError.map(AppState.error) ?? .idle
            }
            appendLog("[ColabOrchestrator] Post-stop verification failed: \(discoveryError)")
        } else if totalRemaining > 0 {
            lastStopVerification = .remainingActive(
                sessionsCount: remaining.count,
                assignmentsCount: totalRemaining,
                burnRatePerHour: refreshedUsage?.usageRatePerHour,
                verifiedAt: now
            )
            if clearLocalRuntimeState {
                state = teardownError.map(AppState.error) ?? .idle
            }
            appendLog("[ColabOrchestrator] Verification warning: \(totalRemaining) active Colab assignment(s) still detected.")
        } else if let teardownError {
            lastStopVerification = .unverified(detail: teardownErrorDetail ?? teardownError.localizedMessage(language: settings.language), verifiedAt: now)
            if clearLocalRuntimeState {
                state = .error(teardownError)
            }
            appendLog("[ColabOrchestrator] Stop completed with warning: \(teardownErrorDetail ?? "unknown")")
        } else {
            lastStopVerification = .verifiedClear(
                terminatedCount: attemptedCount,
                remainingBalance: refreshedUsage?.balance,
                verifiedAt: now
            )
            if clearLocalRuntimeState {
                state = .idle
            }
            appendLog("[ColabOrchestrator] Verified: 0 active Colab runtimes remaining.")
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

    /// Executes `python3 -u -m comfycolab download` over the existing SSH `ControlMaster` socket without opening a duplicate `colab ssh`.
    public func runModelDownload(_ request: ModelDownloadRequest) async throws {
        guard case .ready = state else {
            throw ModelDownloadError.sessionNotReady
        }
        guard request.isValid else {
            throw ModelDownloadError.invalidRequest
        }
        if case .batch = request.mode, ModelDownloadRequest.validBatchEntryCount(in: request.batchText) == 0 {
            throw ModelDownloadError.invalidRequest
        }
        guard !isDownloadingModel else {
            throw ModelDownloadError.downloadAlreadyInProgress
        }
        guard let controlPath = activeControlPath,
              !controlPath.isEmpty,
              activeTunnelHandle != nil else {
            throw ModelDownloadError.controlSocketUnavailable
        }
        if ptyRunner is PTYProcessRunner,
           !FileManager.default.fileExists(atPath: controlPath) {
            throw ModelDownloadError.controlSocketUnavailable
        }

        let downloadToken = UUID()
        let expectedGeneration = sessionGeneration
        let secrets = SSHCommandBuilder.extractedSecrets(from: request)
        let remoteCommand = SSHCommandBuilder.buildDownloadCommand(
            request: request,
            driveDataPath: settings.driveDataPath
        )
        let sshArgs = SSHCommandBuilder.buildControlCommandArguments(
            controlPath: controlPath,
            remoteCommand: remoteCommand
        )
        let redactedCommandPreview = SSHCommandBuilder.redactedLogPreview(remoteCommand, secrets: secrets)

        isDownloadingModel = true
        modelDownloadLogs.removeAll()
        modelDownloadStatus = AppStrings.text(.downloaderDownloadingStatus, language: settings.language)

        defer {
            if activeDownloadToken == downloadToken {
                activeDownloadHandle = nil
                activeDownloadToken = nil
            }
            cancelledDownloadTokens.remove(downloadToken)
            isDownloadingModel = false
        }

        appendLog("[ModelDownloader] Executing via ControlMaster (\(controlPath)): \(redactedCommandPreview)", secrets: secrets)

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
            let detail = SSHCommandBuilder.redactedLogPreview(error.localizedDescription, secrets: secrets)
            modelDownloadStatus = detail
            appendLog("[ModelDownloader] Failed to spawn SSH ControlMaster command: \(detail)", secrets: secrets)
            throw ModelDownloadError.commandFailed(exitCode: -1, detail: detail)
        }

        activeDownloadHandle = handle
        activeDownloadToken = downloadToken

        var recentRedactedLines: [String] = []
        let consumerTask = Task { @MainActor in
            for await chunk in streamPair.stream {
                let cleaned = PTYOutputParser.stripANSI(chunk)
                let redacted = SSHCommandBuilder.redactedLogPreview(cleaned, secrets: secrets)
                let lines = redacted
                    .split(whereSeparator: \.isNewline)
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .filter { !$0.isEmpty }
                guard !lines.isEmpty else { continue }

                appendLog(redacted, secrets: secrets)
                modelDownloadLogs.append(contentsOf: lines)
                if modelDownloadLogs.count > 200 {
                    modelDownloadLogs.removeFirst(modelDownloadLogs.count - 200)
                }
                recentRedactedLines.append(contentsOf: lines)
                if recentRedactedLines.count > 20 {
                    recentRedactedLines.removeFirst(recentRedactedLines.count - 20)
                }
                if let lastLine = lines.last {
                    modelDownloadStatus = lastLine
                }
            }
        }

        let exitCode = await withTaskCancellationHandler {
            await handle.waitUntilExit()
        } onCancel: {
            Task {
                await handle.terminateGracefully(timeout: 3.0)
            }
        }

        streamPair.continuation.finish()
        await consumerTask.value

        let wasCancelled = cancelledDownloadTokens.remove(downloadToken) != nil ||
            Task.isCancelled ||
            sessionGeneration != expectedGeneration ||
            state == .stopping ||
            state == .idle

        if wasCancelled {
            let cancelMessage = ModelDownloadError.cancelled.localizedMessage(language: settings.language)
            modelDownloadStatus = cancelMessage
            appendLog("[ModelDownloader] \(cancelMessage)", secrets: secrets)
            throw ModelDownloadError.cancelled
        }

        guard exitCode == 0 else {
            let rawDetail = recentRedactedLines.last ?? "exit code \(exitCode)"
            let safeDetail = SSHCommandBuilder.redactedLogPreview(rawDetail, secrets: secrets)
            modelDownloadStatus = ModelDownloadError.commandFailed(exitCode: exitCode, detail: safeDetail)
                .localizedMessage(language: settings.language)
            appendLog("[ModelDownloader] Download exited with code \(exitCode): \(safeDetail)", secrets: secrets)
            throw ModelDownloadError.commandFailed(exitCode: exitCode, detail: safeDetail)
        }

        let doneMessage = AppStrings.text(.downloaderSuccessStatus, language: settings.language)
        modelDownloadStatus = doneMessage
        appendLog("[ModelDownloader] \(doneMessage)", secrets: secrets)
    }

    /// Cancels an active model download over the ControlMaster channel without stopping the Colab GPU runtime.
    public func cancelModelDownload() {
        guard isDownloadingModel, let token = activeDownloadToken else {
            return
        }
        cancelledDownloadTokens.insert(token)
        let handle = activeDownloadHandle
        activeDownloadHandle = nil
        activeDownloadToken = nil
        if let handle {
            Task {
                await handle.terminateGracefully(timeout: 3.0)
            }
        }
    }

    private func stopActiveRuntimeForRestart() async {
        if let existingStopTask = activeStopTask {
            await existingStopTask.value
            return
        }

        authReturnState = nil
        await beginCoalescedStop()
    }

    private func beginCoalescedStop() async {
        let sessionToStop = activeSessionName ?? validatedSessionName()
        let shouldStopRemote = canForceStopRemoteRuntime

        state = .stopping
        cancelAuxiliaryTasks()
        telemetryMonitor?.stopMonitoring()
        idleWatchdog?.reset()
        isIdleWatchdogConfigured = false

        let stopToken = UUID()
        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            defer {
                if self.activeStopTaskToken == stopToken {
                    self.activeStopTask = nil
                    self.activeStopTaskToken = nil
                }
            }
            await self.performStopTeardown(sessionToStop: sessionToStop, shouldStopRemote: shouldStopRemote)
        }
        activeStopTask = task
        activeStopTaskToken = stopToken
        await task.value
    }

    private func teardownLocalHandles() async {
        if let downloadHandle = activeDownloadHandle {
            if let token = activeDownloadToken {
                cancelledDownloadTokens.insert(token)
            }
            activeDownloadHandle = nil
            activeDownloadToken = nil
            await downloadHandle.terminateGracefully(timeout: 3.0)
        }

        await terminateActiveTunnelIfNeeded()

        if let interactive = activeInteractiveHandle {
            activeInteractiveHandle = nil
            activeInteractiveHandleToken = nil
            await interactive.terminateGracefully(timeout: 3.0)
        }
    }

    private func performStopTeardown(sessionToStop: String, shouldStopRemote: Bool) async {
        await teardownLocalHandles()

        if shouldStopRemote {
            // Preserve remote runtime tracking across failed stop attempts (e.g., if stopped mid-provisioning).
            hasActiveRemoteRuntime = true
            if resolvedColabBinaryURL == nil {
                refreshPreFlight()
            }
            guard let colabURL = resolvedColabBinaryURL else {
                state = .error(.cliMissing)
                return
            }

            appendLog("[ColabOrchestrator] Stopping Colab session '\(sessionToStop)'...")
            do {
                let result = try await CommandTimeoutExecutor.run(
                    commandRunner: commandRunner,
                    executableURL: colabURL,
                    arguments: ["stop", "-s", sessionToStop],
                    environment: nil,
                    timeoutSeconds: stopTimeoutSeconds
                )
                let combined = PTYOutputParser.stripANSI(result.stdout + "\n" + result.stderr)
                let lower = combined.lowercased()
                let alreadyGone = lower.contains("not found") || lower.contains("no active session")

                guard result.exitCode == 0 || alreadyGone else {
                    let detail = combined.trimmingCharacters(in: .whitespacesAndNewlines)
                    let message = detail.isEmpty ? "exit code \(result.exitCode)" : detail
                    if ColabAuthService.containsAuthPromptOrSignedOutMarker(lower) {
                        state = .error(.colabAuthFailed(detail: message))
                    } else {
                        state = .error(.unknown(detail: "colab stop failed: \(message)"))
                    }
                    return
                }
            } catch {
                state = .error(.unknown(detail: "colab stop failed: \(error.localizedDescription)"))
                return
            }
        }

        hasActiveRemoteRuntime = false
        activeSessionName = nil
        activeLocalPort = nil
        activeLocalURL = nil
        tailscaleURL = nil
        telemetry = nil
        existingSessions.removeAll { $0.id == sessionToStop }
        state = .idle
        appendLog("[ColabOrchestrator] Session stopped cleanly.")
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

    /// Updates live telemetry snapshot and forwards it to the idle watchdog.
    public func applyTelemetrySnapshot(_ snapshot: TelemetrySnapshot) {
        switch state {
        case .ready:
            telemetry = snapshot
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
        tunnelHandle: (any PTYHandleProtocol)? = nil
    ) {
        let name = sessionName ?? validatedSessionName()
        let url = URL(string: "http://127.0.0.1:\(localPort)")!
        resolvedColabBinaryURL = colabBinaryURL
        activeSessionName = name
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

    private func validatedSessionName() -> String {
        let trimmed = settings.sessionName.trimmingCharacters(in: .whitespacesAndNewlines)
        return AppSettings.isValidSessionName(trimmed) ? trimmed : AppSettings.defaultSessionName
    }

    private func preparePreFlightEnvironment() -> URL? {
        refreshPreFlight()
        guard let report = preFlightReport, let colabURL = report.colabBinaryURL else {
            state = .error(.cliMissing)
            return nil
        }

        if !report.hasSSHKey {
            do {
                try preFlightService.ensureEd25519Key()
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

            let localURL = URL(string: "http://127.0.0.1:\(localPort)")!
            let controlPath = SSHCommandBuilder.defaultControlPath(sessionName: sessionName)
            SSHCommandBuilder.removeStaleControlSocket(at: controlPath)
            let authKey = settings.enableTailscaleHybrid ? tailscaleKeyStore.loadAuthKey() : nil
            let remoteCommand = SSHCommandBuilder.buildRemoteBootstrapShellCommand(
                settings: settings,
                tailscaleAuthKey: authKey
            )
            let sshArgs = SSHCommandBuilder.buildTunnelArguments(
                colabBinaryPath: colabBinaryURL.path,
                sessionName: sessionName,
                localPort: localPort,
                remotePort: SSHCommandBuilder.defaultRemotePort,
                controlPath: controlPath,
                forceSSH: attemptForceSSH,
                remoteCommand: remoteCommand
            )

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
            activeTunnelGeneration &+= 1
            let generation = activeTunnelGeneration

            var parser = PTYOutputParser(gpuType: gpuType)
            var accumulatedOutput = ""
            var openedAuthURLs: Set<URL> = []
            var detectedError: AppError?
            let probeGate = ReadinessProbeGate(initiallyOpen: initialForceSSH)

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
                        default:
                            break
                        }
                    }
                }
            }

            let probeInterval = readinessPollIntervalSeconds
            let healthProbe = self.healthProbe
            let outcome = await raceTunnelReadinessOrExit(
                handle: handle,
                localURL: localURL,
                probeInterval: probeInterval,
                attemptTimeout: nil,
                healthProbe: healthProbe,
                probeGate: probeGate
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
                activeLocalURL = localURL
                state = .ready(localURL: localURL)
                if autoOpenBrowserOnReady && settings.openMode == .externalBrowser {
                    _ = browserOpener.open(preferredWorkspaceURL ?? localURL)
                }
                startSteadyStateMonitoring(
                    handle: handle,
                    generation: generation,
                    localURL: localURL,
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
        streamContinuation: AsyncStream<String>.Continuation,
        consumerTask: Task<Void, Never>,
        isReconnect: Bool = false
    ) {
        taskBag.cancel(tunnelMonitorTaskID)
        taskBag.cancel(usagePollTaskID)

        telemetryMonitor?.startMonitoring(
            baseURL: localURL,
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

            let localURL = URL(string: "http://127.0.0.1:\(localPort)")!
            let controlPath = SSHCommandBuilder.defaultControlPath(sessionName: sessionName)
            SSHCommandBuilder.removeStaleControlSocket(at: controlPath)
            let authKey = settings.enableTailscaleHybrid ? tailscaleKeyStore.loadAuthKey() : nil
            let remoteCommand = SSHCommandBuilder.buildRemoteBootstrapShellCommand(
                settings: settings,
                tailscaleAuthKey: authKey
            )
            let sshArgs = SSHCommandBuilder.buildTunnelArguments(
                colabBinaryPath: colabURL.path,
                sessionName: sessionName,
                localPort: localPort,
                remotePort: SSHCommandBuilder.defaultRemotePort,
                controlPath: controlPath,
                forceSSH: true,
                remoteCommand: remoteCommand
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
            activeTunnelGeneration &+= 1
            let generation = activeTunnelGeneration

            var parser = PTYOutputParser(gpuType: activeGPUConfig.gpuType)
            let consumerTask = Task { @MainActor in
                for await chunk in streamPair.stream {
                    guard isCurrentSessionGeneration(expectedGeneration) else { break }
                    appendLog(chunk)
                    let signals = parser.feed(chunk, phase: .bootstrapping)
                    for signal in signals {
                        if case .tailscaleURLDetected(let detectedURL) = signal,
                           tailscaleURL != detectedURL {
                            tailscaleURL = detectedURL
                            appendLog("[ColabOrchestrator] Tailscale Direct URL ready: \(detectedURL.absoluteString)")
                        }
                    }
                }
            }

            let probeInterval = readinessPollIntervalSeconds
            let attemptTimeout = reconnectAttemptTimeoutSeconds
            let healthProbe = self.healthProbe
            let outcome = await raceTunnelReadinessOrExit(
                handle: handle,
                localURL: localURL,
                probeInterval: probeInterval,
                attemptTimeout: attemptTimeout,
                healthProbe: healthProbe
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
                state = .ready(localURL: localURL)
                appendLog("[ColabOrchestrator] Reconnected SSH tunnel cleanly on port \(localPort).")
                startSteadyStateMonitoring(
                    handle: handle,
                    generation: generation,
                    localURL: localURL,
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
        probeGate: ReadinessProbeGate? = nil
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
                        if let deadline, Date() >= deadline {
                            coordinator.resumeOnce(with: .exited(-1))
                            return
                        }
                        try? await Task.sleep(nanoseconds: UInt64(probeInterval * 1_000_000_000))
                        if Task.isCancelled { return }
                        if await healthProbe.isComfyUIReady(at: localURL) {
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

    private func terminateActiveTunnelIfNeeded() async {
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

    private func cancelAuxiliaryTasks() {
        taskBag.cancelAll()
        tunnelMonitorTaskID = nil
        driveTimeoutTaskID = nil
        usagePollTaskID = nil
        activeRaceCoordinator?.cancel()
        activeRaceCoordinator = nil
        reconnectTask?.cancel()
        reconnectTask = nil
        reconnectTaskToken = nil
    }

    private func appendLog(_ rawText: String, secrets: [String] = []) {
        let cleaned = PTYOutputParser.stripANSI(rawText)
        let redacted = SSHCommandBuilder.redactedLogPreview(cleaned, secrets: secrets)
        let lines = redacted.split(whereSeparator: \.isNewline).map(String.init)
        guard !lines.isEmpty else { return }
        logs.append(contentsOf: lines)
        if logs.count > maxLogEntries {
            logs.removeFirst(logs.count - maxLogEntries)
        }
    }
}
