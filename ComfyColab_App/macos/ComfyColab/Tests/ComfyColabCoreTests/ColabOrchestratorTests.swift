import Foundation
import XCTest
@testable import ComfyColabCore

private final class LockedRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var _events: [String] = []
    private var _spawnedCommands: [(executable: String, arguments: [String])] = []
    private var _sentInputs: [(id: Int, input: String)] = []

    var events: [String] {
        lock.lock()
        defer { lock.unlock() }
        return _events
    }

    var spawnedCommands: [(executable: String, arguments: [String])] {
        lock.lock()
        defer { lock.unlock() }
        return _spawnedCommands
    }

    var sentInputs: [(id: Int, input: String)] {
        lock.lock()
        defer { lock.unlock() }
        return _sentInputs
    }

    func appendEvent(_ event: String) {
        lock.lock()
        _events.append(event)
        lock.unlock()
    }

    func clearEvents() {
        lock.lock()
        _events.removeAll()
        lock.unlock()
    }

    func recordSpawn(executable: String, arguments: [String]) {
        lock.lock()
        _spawnedCommands.append((executable, arguments))
        lock.unlock()
    }

    func recordInput(id: Int, input: String) {
        lock.lock()
        _sentInputs.append((id, input))
        lock.unlock()
    }
}

private final class MockPTYHandle: PTYHandleProtocol, @unchecked Sendable {
    let id: Int
    let processIdentifier: pid_t

    private let lock = NSLock()
    private var exited = false
    private var exitCode: Int32 = 0
    private var exitContinuations: [CheckedContinuation<Int32, Never>] = []
    private let onInput: @Sendable (Int, String, MockPTYHandle) -> Void
    private let onTerminate: @Sendable (Int, MockPTYHandle) async -> Int32
    private let onOutput: @Sendable (String) -> Void

    init(
        id: Int,
        onOutput: @escaping @Sendable (String) -> Void,
        onInput: @escaping @Sendable (Int, String, MockPTYHandle) -> Void = { _, _, _ in },
        onTerminate: @escaping @Sendable (Int, MockPTYHandle) async -> Int32 = { _, handle in
            handle.finish(exitCode: 0)
            return 0
        }
    ) {
        self.id = id
        self.processIdentifier = pid_t(10_000 + id)
        self.onOutput = onOutput
        self.onInput = onInput
        self.onTerminate = onTerminate
    }

    func emitOutput(_ chunk: String) {
        onOutput(chunk)
    }

    func finish(exitCode: Int32) {
        lock.lock()
        guard !exited else {
            lock.unlock()
            return
        }
        exited = true
        self.exitCode = exitCode
        let pending = exitContinuations
        exitContinuations.removeAll()
        lock.unlock()

        for continuation in pending {
            continuation.resume(returning: exitCode)
        }
    }

    func sendInput(_ input: String) throws {
        lock.lock()
        let isClosed = exited
        lock.unlock()
        if isClosed {
            throw PTYProcessError.inputStreamClosed
        }
        onInput(id, input, self)
    }

    @discardableResult
    func terminateGracefully(timeout: TimeInterval) async -> Int32 {
        if let code = exitedExitCodeSnapshot() {
            return code
        }
        return await onTerminate(id, self)
    }

    private func exitedExitCodeSnapshot() -> Int32? {
        lock.lock()
        defer { lock.unlock() }
        return exited ? exitCode : nil
    }

    func waitUntilExit() async -> Int32 {
        await withCheckedContinuation { continuation in
            lock.lock()
            if exited {
                let code = exitCode
                lock.unlock()
                continuation.resume(returning: code)
                return
            }
            exitContinuations.append(continuation)
            lock.unlock()
        }
    }
}

private final class MockTunnelFactory: PTYRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var nextID = 1
    private var handles: [MockPTYHandle] = []
    private let spawnHandler: @Sendable (Int, URL, [String], MockPTYHandle) -> Void
    private let terminateHandler: @Sendable (Int, MockPTYHandle) async -> Int32
    private let inputHandler: @Sendable (Int, String, MockPTYHandle) -> Void
    let recorder: LockedRecorder

    init(
        recorder: LockedRecorder = LockedRecorder(),
        onTerminate: (@Sendable (Int) -> Void)? = nil,
        onSpawn: (@Sendable (Int) -> Void)? = nil,
        terminateDelayNanoseconds: UInt64 = 0,
        inputHandler: @escaping @Sendable (Int, String, MockPTYHandle) -> Void = { _, _, _ in },
        spawnHandler: @escaping @Sendable (Int, URL, [String], MockPTYHandle) -> Void = { _, _, _, _ in }
    ) {
        self.recorder = recorder
        self.inputHandler = inputHandler
        self.spawnHandler = { id, url, args, handle in
            onSpawn?(id)
            spawnHandler(id, url, args, handle)
        }
        self.terminateHandler = { id, handle in
            if terminateDelayNanoseconds > 0 {
                try? await Task.sleep(nanoseconds: terminateDelayNanoseconds)
            }
            onTerminate?(id)
            handle.finish(exitCode: 0)
            return 0
        }
    }

    func spawn(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]?,
        onOutput: @escaping @Sendable (String) -> Void
    ) throws -> any PTYHandleProtocol {
        lock.lock()
        let id = nextID
        nextID += 1
        lock.unlock()

        recorder.recordSpawn(executable: executableURL.path, arguments: arguments)

        let capturedInput = inputHandler
        let capturedTerminate = terminateHandler
        let capturedRecorder = recorder

        let handle = MockPTYHandle(
            id: id,
            onOutput: onOutput,
            onInput: { handleID, input, h in
                capturedRecorder.recordInput(id: handleID, input: input)
                capturedInput(handleID, input, h)
            },
            onTerminate: capturedTerminate
        )

        lock.lock()
        handles.append(handle)
        lock.unlock()

        spawnHandler(id, executableURL, arguments, handle)
        return handle
    }

    var spawnedHandles: [MockPTYHandle] {
        lock.lock()
        defer { lock.unlock() }
        return handles
    }
}

private struct MockSessionDiscovery: SessionDiscovering {
    let sessions: [ColabSessionRecord]
    var statusResult: Bool = true

    func discoverSessions(colabBinaryURL: URL?) async throws -> [ColabSessionRecord] {
        sessions
    }

    func verifySessionAlive(sessionName: String, colabBinaryURL: URL) async -> Bool {
        statusResult
    }
}

private final class MockCommandRunner: PreFlightCommandRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var _invocations: [(executablePath: String, arguments: [String])] = []
    private let handler: @Sendable (URL, [String], [String: String]?) throws -> PreFlightCommandResult

    var invocations: [(executablePath: String, arguments: [String])] {
        lock.lock()
        defer { lock.unlock() }
        return _invocations
    }

    init(handler: @escaping @Sendable (URL, [String], [String: String]?) throws -> PreFlightCommandResult) {
        self.handler = handler
    }

    func run(executableURL: URL, arguments: [String], environment: [String: String]?) throws -> PreFlightCommandResult {
        lock.lock()
        _invocations.append((executableURL.path, arguments))
        lock.unlock()
        return try handler(executableURL, arguments, environment)
    }
}

private final class MockHealthProbe: LocalHealthProbing, @unchecked Sendable {
    private let lock = NSLock()
    private var _checkedURLs: [URL] = []
    private let handler: @Sendable (URL) -> Bool

    var checkedURLs: [URL] {
        lock.lock()
        defer { lock.unlock() }
        return _checkedURLs
    }

    init(handler: @escaping @Sendable (URL) -> Bool = { _ in true }) {
        self.handler = handler
    }

    func isComfyUIReady(at baseURL: URL) async -> Bool {
        recordCheckedURL(baseURL)
        return handler(baseURL)
    }

    private func recordCheckedURL(_ baseURL: URL) {
        lock.lock()
        _checkedURLs.append(baseURL)
        lock.unlock()
    }
}

private final class MockBrowserOpener: BrowserOpening, @unchecked Sendable {
    private let lock = NSLock()
    private var _openedURLs: [URL] = []

    var openedURLs: [URL] {
        lock.lock()
        defer { lock.unlock() }
        return _openedURLs
    }

    @MainActor
    @discardableResult
    func open(_ url: URL) -> Bool {
        lock.lock()
        _openedURLs.append(url)
        lock.unlock()
        return true
    }
}

private final class AsyncSessionDiscovery: SessionDiscovering, @unchecked Sendable {
    private let sessions: [ColabSessionRecord]
    private let verifyHandler: @Sendable (String, URL) async -> Bool

    init(
        sessions: [ColabSessionRecord],
        verifyHandler: @escaping @Sendable (String, URL) async -> Bool
    ) {
        self.sessions = sessions
        self.verifyHandler = verifyHandler
    }

    func discoverSessions(colabBinaryURL: URL?) async throws -> [ColabSessionRecord] {
        sessions
    }

    func verifySessionAlive(sessionName: String, colabBinaryURL: URL) async -> Bool {
        await verifyHandler(sessionName, colabBinaryURL)
    }
}

@MainActor
private final class InlineTelemetryMonitor: TelemetryMonitoring {
    private(set) var startedURLs: [URL] = []
    private(set) var stopCount = 0
    private var snapshotCallback: (@MainActor (TelemetrySnapshot) -> Void)?
    private var failureCallback: (@MainActor (Int) -> Void)?

    func startMonitoring(
        baseURL: URL,
        onSnapshot: @escaping @MainActor (TelemetrySnapshot) -> Void,
        onConsecutiveFailures: @escaping @MainActor (Int) -> Void
    ) {
        startedURLs.append(baseURL)
        snapshotCallback = onSnapshot
        failureCallback = onConsecutiveFailures
    }

    func stopMonitoring() {
        stopCount += 1
        snapshotCallback = nil
        failureCallback = nil
    }

    func emitSnapshot(_ snapshot: TelemetrySnapshot) {
        snapshotCallback?(snapshot)
    }

    func emitFailures(_ count: Int) {
        failureCallback?(count)
    }
}

@MainActor
private final class InlineIdleWatchdog: IdleWatchdogMonitoring {
    private(set) var configuredMinutes: [Int] = []
    private(set) var updatedLimitMinutes: [Int] = []
    private(set) var pauseCount = 0
    private(set) var resumeCount = 0
    private(set) var recordedSnapshots: [(TelemetrySnapshot, Bool)] = []
    private(set) var resetCount = 0

    func configure(
        idleStopMinutes: Int,
        onWarning: @escaping @MainActor (TimeInterval) -> Void,
        onTimeout: @escaping @MainActor () -> Void
    ) {
        configuredMinutes.append(idleStopMinutes)
    }

    func updateLimitMinutes(_ minutes: Int) {
        updatedLimitMinutes.append(minutes)
    }

    func pause() {
        pauseCount += 1
    }

    func resume() {
        resumeCount += 1
    }

    func recordSnapshot(_ snapshot: TelemetrySnapshot, isReconnecting: Bool) {
        recordedSnapshots.append((snapshot, isReconnecting))
    }

    func reset() {
        resetCount += 1
    }
}

private struct MockPortProber: PortProbing {
    let availablePorts: Set<Int>

    func isPortAvailable(_ port: Int) -> Bool {
        availablePorts.contains(port)
    }
}

private final class CountingSessionDiscovery: SessionDiscovering, @unchecked Sendable {
    private let lock = NSLock()
    private let sessions: [ColabSessionRecord]
    private var _discoverCallCount = 0

    var discoverCallCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return _discoverCallCount
    }

    init(sessions: [ColabSessionRecord]) {
        self.sessions = sessions
    }

    func discoverSessions(colabBinaryURL: URL?) async throws -> [ColabSessionRecord] {
        incrementCount()
        return sessions
    }

    func verifySessionAlive(sessionName: String, colabBinaryURL: URL) async -> Bool {
        true
    }

    private func incrementCount() {
        lock.lock()
        _discoverCallCount += 1
        lock.unlock()
    }
}

private final class InMemorySavedAccountStore: SavedAccountStoring, @unchecked Sendable {
    private let lock = NSLock()
    private var _accounts: [SavedColabAccount]

    init(initialAccounts: [SavedColabAccount] = []) {
        self._accounts = initialAccounts
    }

    func loadAccounts() -> [SavedColabAccount] {
        lock.lock()
        defer { lock.unlock() }
        return _accounts.sorted { $0.lastUsedAt > $1.lastUsedAt }
    }

    func saveAccounts(_ accounts: [SavedColabAccount]) {
        lock.lock()
        _accounts = accounts.sorted { $0.lastUsedAt > $1.lastUsedAt }
        lock.unlock()
    }
}

private final class MockAccountVault: ColabAccountVaulting, @unchecked Sendable {
    private let lock = NSLock()
    private var _tokens: Set<String>
    private var _stashedSessions: [String: String]
    private var _activeSessionMarker: String?
    private var _saveCalls: [String] = []
    private var _restoreCalls: [String] = []
    private var _deleteCalls: [String] = []
    private let onRestoreToken: (@Sendable (String) -> Void)?
    private let restoreSessionsError: (any Error)?

    init(
        initialTokens: Set<String> = [],
        initialStashedSessions: [String: String] = [:],
        activeSessionMarker: String? = nil,
        onRestoreToken: (@Sendable (String) -> Void)? = nil,
        restoreSessionsError: (any Error)? = nil
    ) {
        self._tokens = Set(initialTokens.map { $0.trimmingCharacters(in: .whitespacesAndNewlines).lowercased() })
        var normalizedStash: [String: String] = [:]
        for (email, marker) in initialStashedSessions {
            normalizedStash[email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()] = marker
        }
        self._stashedSessions = normalizedStash
        self._activeSessionMarker = activeSessionMarker
        self.onRestoreToken = onRestoreToken
        self.restoreSessionsError = restoreSessionsError
    }

    var activeSessionMarker: String? {
        lock.lock()
        defer { lock.unlock() }
        return _activeSessionMarker
    }

    var saveCalls: [String] {
        lock.lock()
        defer { lock.unlock() }
        return _saveCalls
    }

    var restoreCalls: [String] {
        lock.lock()
        defer { lock.unlock() }
        return _restoreCalls
    }

    var deleteCalls: [String] {
        lock.lock()
        defer { lock.unlock() }
        return _deleteCalls
    }

    func stashedSession(forEmail email: String) -> String? {
        let key = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        lock.lock()
        defer { lock.unlock() }
        return _stashedSessions[key]
    }

    func saveActiveToken(forEmail email: String, colabBinaryURL: URL) async throws {
        saveSync(email)
    }

    func restoreToken(forEmail email: String, colabBinaryURL: URL) async throws {
        let normalized = try restoreSync(email)
        onRestoreToken?(normalized)
    }

    func deleteToken(forEmail email: String, colabBinaryURL: URL) async throws {
        deleteSync(email)
    }

    func hasStoredToken(forEmail email: String, colabBinaryURL: URL) async -> Bool {
        hasTokenSync(email)
    }

    func stashActiveSessionsFile(forEmail email: String) throws {
        let key = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        lock.lock()
        defer { lock.unlock() }
        if let active = _activeSessionMarker {
            _stashedSessions[key] = active
        } else {
            _stashedSessions.removeValue(forKey: key)
        }
    }

    func restoreSessionsFile(forEmail email: String) throws {
        if let restoreSessionsError {
            throw restoreSessionsError
        }
        let key = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        lock.lock()
        defer { lock.unlock() }
        _activeSessionMarker = _stashedSessions[key]
    }

    func clearActiveSessionsFile() throws {
        lock.lock()
        _activeSessionMarker = nil
        lock.unlock()
    }

    func removeStashedSessionsFile(forEmail email: String) {
        let key = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        lock.lock()
        _stashedSessions.removeValue(forKey: key)
        lock.unlock()
    }

    private func saveSync(_ email: String) {
        let key = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        lock.lock()
        _tokens.insert(key)
        _saveCalls.append(key)
        lock.unlock()
    }

    private func restoreSync(_ email: String) throws -> String {
        let key = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        lock.lock()
        defer { lock.unlock() }
        guard _tokens.contains(key) else {
            throw ColabAccountVaultError.missingSavedToken(email: email)
        }
        _restoreCalls.append(key)
        return key
    }

    private func deleteSync(_ email: String) {
        let key = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        lock.lock()
        _tokens.remove(key)
        _deleteCalls.append(key)
        lock.unlock()
    }

    private func hasTokenSync(_ email: String) -> Bool {
        let key = email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        lock.lock()
        defer { lock.unlock() }
        return _tokens.contains(key)
    }
}

private final class MockAuthService: ColabAuthServicing, @unchecked Sendable {
    private let lock = NSLock()
    private var _status: ColabAuthStatus
    private var _checkCount = 0
    private var _signOutCount = 0
    private var _computeUsage: ColabComputeUsage?
    private var signOutError: Error?

    var signOutCount: Int {
        lock.lock()
        defer { lock.unlock() }
        return _signOutCount
    }

    init(initialStatus: ColabAuthStatus = .signedOut, signOutError: Error? = nil) {
        self._status = initialStatus
        self.signOutError = signOutError
    }

    func setStatus(_ status: ColabAuthStatus) {
        lock.lock()
        _status = status
        lock.unlock()
    }

    func setComputeUsage(_ usage: ColabComputeUsage?) {
        lock.lock()
        _computeUsage = usage
        lock.unlock()
    }

    func checkAuthStatus(colabBinaryURL: URL) async -> ColabAuthStatus {
        nextCheckedStatus()
    }

    func signOut(colabBinaryURL: URL) async throws {
        if let err = applySignOut() {
            throw err
        }
    }

    func fetchComputeUsage(colabBinaryURL: URL) async -> ColabComputeUsage? {
        lockedComputeUsage()
    }

    private func lockedComputeUsage() -> ColabComputeUsage? {
        lock.lock()
        defer { lock.unlock() }
        return _computeUsage
    }

    private func nextCheckedStatus() -> ColabAuthStatus {
        lock.lock()
        _checkCount += 1
        let current = _status
        lock.unlock()
        return current
    }

    private func applySignOut() -> Error? {
        lock.lock()
        _signOutCount += 1
        let err = signOutError
        if err == nil {
            _status = .signedOut
        }
        lock.unlock()
        return err
    }
}

final class ColabOrchestratorTests: XCTestCase {
    private func makePreFlightFixture() throws -> (tmpDir: URL, preFlightService: PreFlightService, colabURL: URL) {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ColabOrchestratorTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)

        let binDir = tmpDir.appendingPathComponent(".local/bin", isDirectory: true)
        try FileManager.default.createDirectory(at: binDir, withIntermediateDirectories: true)
        let colabURL = binDir.appendingPathComponent("colab", isDirectory: false)
        FileManager.default.createFile(
            atPath: colabURL.path,
            contents: Data("#!/bin/sh\nexit 0\n".utf8),
            attributes: [.posixPermissions: 0o755]
        )

        let sshDir = tmpDir.appendingPathComponent(".ssh", isDirectory: true)
        try FileManager.default.createDirectory(at: sshDir, withIntermediateDirectories: true)
        try Data("PRIVATE_KEY".utf8).write(to: sshDir.appendingPathComponent("id_ed25519"))
        try Data("ssh-ed25519 AAAA test@mac".utf8).write(to: sshDir.appendingPathComponent("id_ed25519.pub"))

        let preFlight = PreFlightService(
            homeDirectory: tmpDir,
            extraSearchDirectories: [binDir],
            standardSearchDirectories: [],
            environmentPath: nil
        )
        try preFlight.ensureSettingsDisableUpdateCheck()
        return (tmpDir, preFlight, colabURL)
    }

    func testReconnectAwaitsOldProcessExitBeforeSpawningNewTunnel() async {
        let recorder = LockedRecorder()
        let mockFactory = MockTunnelFactory(
            recorder: recorder,
            onTerminate: { id in recorder.appendEvent("terminated-\(id)") },
            onSpawn: { id in recorder.appendEvent("spawned-\(id)") },
            terminateDelayNanoseconds: 30_000_000
        )
        let orchestrator = await ColabOrchestrator(
            ptyRunner: mockFactory,
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in true },
            browserOpener: MockBrowserOpener(),
            reconnectCooldownSeconds: 0.05,
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )
        await orchestrator.seedReadyStateForTesting(localPort: 8188)
        recorder.clearEvents()

        await orchestrator.handleUnexpectedTunnelDisconnect()

        XCTAssertEqual(recorder.events, ["terminated-1", "spawned-2"])
        let currentState = await orchestrator.state
        XCTAssertEqual(currentState, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))

        let spawn2Args = recorder.spawnedCommands.last?.arguments ?? []
        XCTAssertTrue(spawn2Args.contains { $0.contains("--force") })
    }

    func testReattachDiscoversExistingComfyAppSession() async {
        let mockCLI = MockSessionDiscovery(sessions: [
            ColabSessionRecord(id: "comfy-app", gpu: "T4", status: "running", source: .cli)
        ])
        let orchestrator = await ColabOrchestrator(sessionDiscovery: mockCLI)
        await orchestrator.checkExistingSessions()
        let found = await orchestrator.existingSessions
        XCTAssertEqual(found.map(\.id), ["comfy-app"])
    }

    func testSessionDiscoveryHandlesHardwareCPUAndFallsBackToSessionsJson() async throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("SessionDiscovery-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let sessionsJSONURL = tmpDir.appendingPathComponent("sessions.json")
        let jsonPayload = """
        {
          "comfy-app": {
            "endpoint": "m-s-123",
            "variant": "GPU",
            "accelerator": "L4",
            "machine_shape": "standard"
          },
          "cpu-fallback": {
            "endpoint": "m-s-456",
            "variant": "CPU",
            "accelerator": null,
            "machine_shape": "standard"
          }
        }
        """
        try Data(jsonPayload.utf8).write(to: sessionsJSONURL)

        let cliOutput = """
        [comfy-app] https://colab-1.example | Hardware: T4 | Shape: standard | Variant: GPU
        [cpu-box] https://colab-2.example | Hardware: CPU | Shape: standard | Variant: CPU
        """
        let cliRunner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 0, stdout: cliOutput, stderr: "")
        }
        let discoveryCLI = ColabSessionDiscovery(commandRunner: cliRunner, sessionsFileURL: sessionsJSONURL)
        let cliRecords = try await discoveryCLI.discoverSessions(colabBinaryURL: URL(fileURLWithPath: "/usr/local/bin/colab"))
        XCTAssertEqual(
            cliRecords,
            [
                ColabSessionRecord(id: "comfy-app", endpoint: "https://colab-1.example", gpu: "T4", status: "running", source: .cli),
                ColabSessionRecord(id: "cpu-box", endpoint: "https://colab-2.example", gpu: "CPU", status: "running", source: .cli)
            ]
        )

        // When `colab sessions` exits non-zero, fallback reads sessions.json cleanly.
        let failingRunner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 1, stdout: "", stderr: "temporary error")
        }
        let discoveryFallback = ColabSessionDiscovery(commandRunner: failingRunner, sessionsFileURL: sessionsJSONURL)
        let fallbackRecords = try await discoveryFallback.discoverSessions(colabBinaryURL: URL(fileURLWithPath: "/usr/local/bin/colab"))
        XCTAssertEqual(fallbackRecords.count, 2)
        XCTAssertTrue(fallbackRecords.contains(ColabSessionRecord(id: "comfy-app", endpoint: "m-s-123", gpu: "L4", status: "running", source: .sessionsJson)))
        XCTAssertTrue(fallbackRecords.contains(ColabSessionRecord(id: "cpu-fallback", endpoint: "m-s-456", gpu: nil, status: "running", source: .sessionsJson)))

        // Explicit server empty notice must not return stale sessions.json entries.
        let emptyServerRunner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 0, stdout: "[colab] No active sessions found on server.\n", stderr: "")
        }
        let discoveryEmpty = ColabSessionDiscovery(commandRunner: emptyServerRunner, sessionsFileURL: sessionsJSONURL)
        let emptyRecords = try await discoveryEmpty.discoverSessions(colabBinaryURL: URL(fileURLWithPath: "/usr/local/bin/colab"))
        XCTAssertEqual(emptyRecords, [])
    }

    func testReattachSessionWithHardwareCPUSucceedsWithForceSSH() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let recorder = LockedRecorder()
        let ptyFactory = MockTunnelFactory(recorder: recorder, spawnHandler: { _, _, _, handle in
            DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(10)) {
                handle.emitOutput("[COMFYCOLAB_STAGE:REPO_SYNC]\n[COMFYCOLAB_STAGE:REATTACHED]\n[COMFYCOLAB_STAGE:READY]\n")
            }
        })
        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            portProbe: MockPortProber(availablePorts: [8188]),
            sessionDiscovery: MockSessionDiscovery(sessions: [
                ColabSessionRecord(id: "cpu-box", gpu: "CPU", status: "running", source: .cli)
            ]),
            healthProbe: MockHealthProbe { _ in true },
            browserOpener: MockBrowserOpener(),
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.reattachSession(ColabSessionRecord(id: "cpu-box", gpu: "CPU", status: "running", source: .cli))

        let state = await orchestrator.state
        let hasRuntime = await orchestrator.hasActiveRemoteRuntime
        let activeName = await orchestrator.activeSessionName
        XCTAssertEqual(state, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
        XCTAssertTrue(hasRuntime)
        XCTAssertEqual(activeName, "cpu-box")
        XCTAssertEqual(recorder.spawnedCommands.count, 1)
        XCTAssertTrue(recorder.spawnedCommands[0].arguments.contains("ProxyCommand=\(fixture.colabURL.path) ssh --proxy-mode --force -s cpu-box"))
    }

    func testStartSessionOAuthAndDriveMountNoDuplicateBrowserAndEnterSubmission() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let recorder = LockedRecorder()
        let browserOpener = MockBrowserOpener()
        let ptyFactory = MockTunnelFactory(
            recorder: recorder,
            inputHandler: { id, input, handle in
                if id == 1 && input.contains("oauth-code-xyz") {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput("[colab] Session READY.\n")
                        handle.finish(exitCode: 0)
                    }
                } else if id == 2 && input == "\n" {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput("\n[colab] Credentials propagated. Resuming mount...\n")
                        handle.finish(exitCode: 0)
                    }
                }
            },
            spawnHandler: { id, _, _, handle in
                if id == 1 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput(
                            "To authorize colab-cli, visit this URL in any browser:\n\n  https://accounts.google.com/o/oauth2/auth?client_id=764&token_usage=remote\n\nAfter approving, Google will display an authorization code.\nEnter the authorization code: "
                        )
                    }
                } else if id == 2 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput(
                            "[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\n\nhttps://accounts.google.com/o/oauth2/v2/auth?scope=drive\n\n[colab] Opened the authorization page in your default browser.\nPress Enter after you have granted access... "
                        )
                    }
                } else if id == 3 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput("[COMFYCOLAB_STAGE:REPO_SYNC]\n[COMFYCOLAB_STAGE:CUSTOM_NODES]\n[COMFYCOLAB_STAGE:READY]\n")
                    }
                }
            }
        )

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            portProbe: MockPortProber(availablePorts: [8189]),
            healthProbe: MockHealthProbe { _ in true },
            browserOpener: browserOpener,
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: true
        )

        let sessionTask = Task { @MainActor in
            await orchestrator.startSession(gpu: GPUConfig(gpuType: .a100, highMem: true))
        }

        // Wait for Colab OAuth prompt
        let reachedColabAuth = await waitUntil(timeoutSeconds: 2.0) {
            if case .waitingForColabAuth = orchestrator.state { return true }
            return false
        }
        XCTAssertTrue(reachedColabAuth)
        XCTAssertEqual(
            browserOpener.openedURLs.map(\.absoluteString),
            ["https://accounts.google.com/o/oauth2/auth?client_id=764&token_usage=remote"]
        )

        await orchestrator.submitAuthInput("oauth-code-xyz")

        // Wait for Drive Mount prompt (CLI already opened browser -> no duplicate browser open)
        let reachedDriveAuth = await waitUntil(timeoutSeconds: 2.0) {
            if case .waitingForDriveAuth(_, .pressEnter, _) = orchestrator.state { return true }
            return false
        }
        XCTAssertTrue(reachedDriveAuth)
        XCTAssertEqual(browserOpener.openedURLs.count, 1)

        await orchestrator.submitAuthInput("")
        await sessionTask.value

        let finalState = await orchestrator.state
        XCTAssertEqual(finalState, .ready(localURL: URL(string: "http://127.0.0.1:8189")!))
        XCTAssertEqual(recorder.sentInputs.count, 2)
        XCTAssertEqual(recorder.sentInputs[0].input, "oauth-code-xyz\n")
        XCTAssertEqual(recorder.sentInputs[1].input, "\n")

        // External browser mode opens ComfyUI URL once on initial ready, never duplicating Drive tab.
        XCTAssertEqual(
            browserOpener.openedURLs.map(\.absoluteString),
            [
                "https://accounts.google.com/o/oauth2/auth?client_id=764&token_usage=remote",
                "http://127.0.0.1:8189"
            ]
        )
        XCTAssertEqual(recorder.spawnedCommands.count, 3)
        XCTAssertEqual(recorder.spawnedCommands[0].arguments, ["new", "-s", "comfy-app", "--gpu", "A100", "--high-mem"])
        XCTAssertEqual(recorder.spawnedCommands[1].arguments, ["drivemount", "-s", "comfy-app"])
        XCTAssertTrue(recorder.spawnedCommands[2].arguments.contains("ProxyCommand=\(fixture.colabURL.path) ssh --proxy-mode -s comfy-app"))
    }

    func testDriveMountFallbackOpensBrowserAndTimeoutPreservesRemoteRuntimeForForceStop() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let browserOpener = MockBrowserOpener()
        let commandRunner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 0, stdout: "Stopped", stderr: "")
        }
        let ptyFactory = MockTunnelFactory(spawnHandler: { id, _, _, handle in
            if id == 1 {
                handle.emitOutput("[colab] Session READY.\n")
                handle.finish(exitCode: 0)
            } else if id == 2 {
                // Notice absence of "[colab] Opened the authorization page in your default browser."
                handle.emitOutput("[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\nhttps://accounts.google.com/o/oauth2/v2/auth?scope=drive\nPress Enter after you have granted access... ")
            }
        })

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: commandRunner,
            browserOpener: browserOpener,
            driveAuthTimeoutSeconds: 0.08,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.startSession(gpu: .default)

        let state = await orchestrator.state
        let hasRuntime = await orchestrator.hasActiveRemoteRuntime
        let activeName = await orchestrator.activeSessionName
        XCTAssertEqual(state, .error(.driveMountTimeout))
        XCTAssertTrue(hasRuntime)
        XCTAssertEqual(activeName, "comfy-app")
        XCTAssertEqual(
            browserOpener.openedURLs.map(\.absoluteString),
            ["https://accounts.google.com/o/oauth2/v2/auth?scope=drive"]
        )

        // Force Stop after mid-session error still cleans up the provisioned VM via `colab stop -s`.
        await orchestrator.stopSession()
        let stoppedState = await orchestrator.state
        let runtimeAfterStop = await orchestrator.hasActiveRemoteRuntime
        XCTAssertEqual(stoppedState, .idle)
        XCTAssertFalse(runtimeAfterStop)
        XCTAssertEqual(commandRunner.invocations.count, 1)
        XCTAssertEqual(commandRunner.invocations[0].arguments, ["stop", "-s", "comfy-app"])
    }

    func testHTTP429DuringBootstrapRetriesWithForceSSH() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let recorder = LockedRecorder()
        let ptyFactory = MockTunnelFactory(
            recorder: recorder,
            onTerminate: { id in recorder.appendEvent("terminated-\(id)") },
            onSpawn: { id in recorder.appendEvent("spawned-\(id)") },
            spawnHandler: { id, _, _, handle in
                if id == 1 {
                    handle.emitOutput("[colab] Session READY.\n")
                    handle.finish(exitCode: 0)
                } else if id == 2 {
                    handle.emitOutput("[colab] Credentials propagated. Resuming mount...\n")
                    handle.finish(exitCode: 0)
                } else if id == 3 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput("[colab] Already-active SSH session (HTTP 429): pass --force\n")
                        handle.finish(exitCode: 1)
                    }
                } else if id == 4 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput("[COMFYCOLAB_STAGE:READY]\n")
                    }
                }
            }
        )

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in
                recorder.spawnedCommands.count >= 4
            },
            browserOpener: MockBrowserOpener(),
            reconnectCooldownSeconds: 0.02,
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.startSession(gpu: .default)

        let state = await orchestrator.state
        XCTAssertEqual(state, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))

        let firstSSHArgs = recorder.spawnedCommands[2].arguments
        let retrySSHArgs = recorder.spawnedCommands[3].arguments
        XCTAssertTrue(firstSSHArgs.contains("ProxyCommand=\(fixture.colabURL.path) ssh --proxy-mode -s comfy-app"))
        XCTAssertTrue(retrySSHArgs.contains("ProxyCommand=\(fixture.colabURL.path) ssh --proxy-mode --force -s comfy-app"))
    }

    func testReconnectExhaustingAttemptsSetsErrorWhilePreservingForceStopCleanup() async {
        let recorder = LockedRecorder()
        let commandRunner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 0, stdout: "", stderr: "")
        }
        let ptyFactory = MockTunnelFactory(recorder: recorder, spawnHandler: { id, _, _, handle in
            if id >= 2 {
                DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                    handle.finish(exitCode: 255)
                }
            }
        })

        let orchestrator = await ColabOrchestrator(
            ptyRunner: ptyFactory,
            commandRunner: commandRunner,
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in false },
            browserOpener: MockBrowserOpener(),
            reconnectCooldownSeconds: 0.01,
            readinessPollIntervalSeconds: 0.01,
            maxReconnectAttempts: 5,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.seedReadyStateForTesting(localPort: 8188)
        await orchestrator.handleUnexpectedTunnelDisconnect()

        let errorState = await orchestrator.state
        let hasRuntime = await orchestrator.hasActiveRemoteRuntime
        XCTAssertEqual(errorState, .error(.unknown(detail: "Mất kết nối tới ComfyUI sau 5 lần thử")))
        XCTAssertTrue(hasRuntime)
        // 1 initial seeded tunnel + 5 reconnect attempts
        XCTAssertEqual(recorder.spawnedCommands.count, 6)

        await orchestrator.stopSession()
        let idleState = await orchestrator.state
        XCTAssertEqual(idleState, .idle)
        XCTAssertEqual(commandRunner.invocations.last?.arguments, ["stop", "-s", "comfy-app"])
    }

    func testStopSessionTerminatesTunnelAndClearsState() async {
        let recorder = LockedRecorder()
        let commandRunner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 0, stdout: "", stderr: "")
        }
        let ptyFactory = MockTunnelFactory(
            recorder: recorder,
            onTerminate: { id in recorder.appendEvent("terminated-\(id)") }
        )

        let orchestrator = await ColabOrchestrator(
            ptyRunner: ptyFactory,
            commandRunner: commandRunner,
            autoOpenBrowserOnReady: false
        )
        await orchestrator.seedReadyStateForTesting(localPort: 8188)
        await orchestrator.stopSession()

        let finalState = await orchestrator.state
        let hasRuntime = await orchestrator.hasActiveRemoteRuntime
        let activePort = await orchestrator.activeLocalPort
        let activeURL = await orchestrator.activeLocalURL
        XCTAssertEqual(finalState, .idle)
        XCTAssertFalse(hasRuntime)
        XCTAssertNil(activePort)
        XCTAssertNil(activeURL)
        XCTAssertEqual(recorder.events, ["terminated-1"])
        XCTAssertEqual(commandRunner.invocations.count, 1)
        XCTAssertEqual(commandRunner.invocations[0].arguments, ["stop", "-s", "comfy-app"])
    }

    func testUnexpectedTunnelExitWhileReadyAutoReconnectsWithForceSSH() async {
        let recorder = LockedRecorder()
        let ptyFactory = MockTunnelFactory(
            recorder: recorder,
            onTerminate: { id in recorder.appendEvent("terminated-\(id)") },
            onSpawn: { id in recorder.appendEvent("spawned-\(id)") }
        )

        let orchestrator = await ColabOrchestrator(
            ptyRunner: ptyFactory,
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in
                recorder.spawnedCommands.count >= 2
            },
            browserOpener: MockBrowserOpener(),
            reconnectCooldownSeconds: 0.02,
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.seedReadyStateForTesting(localPort: 8188)
        let firstHandle = try? XCTUnwrap(ptyFactory.spawnedHandles.first)
        XCTAssertNotNil(firstHandle)
        firstHandle?.finish(exitCode: 255)

        let reconnected = await waitUntil(timeoutSeconds: 2.0) {
            recorder.spawnedCommands.count == 2 &&
                orchestrator.state == .ready(localURL: URL(string: "http://127.0.0.1:8188")!)
        }
        XCTAssertTrue(reconnected)
        XCTAssertTrue(recorder.spawnedCommands[1].arguments.contains { $0.contains("--force") })
    }

    func testLocalPortBusyFailsGracefullyWhenRangeExhausted() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let ptyFactory = MockTunnelFactory(spawnHandler: { id, _, _, handle in
            if id == 1 {
                handle.emitOutput("[colab] Session READY.\n")
                handle.finish(exitCode: 0)
            } else if id == 2 {
                handle.emitOutput("[colab] Credentials propagated. Resuming mount...\n")
                handle.finish(exitCode: 0)
            }
        })

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            portProbe: MockPortProber(availablePorts: []),
            browserOpener: MockBrowserOpener(),
            autoOpenBrowserOnReady: false
        )

        await orchestrator.startSession(gpu: .default)
        let state = await orchestrator.state
        let hasRuntime = await orchestrator.hasActiveRemoteRuntime
        XCTAssertEqual(state, .error(.localPortBusy(range: 8188...8199)))
        XCTAssertTrue(hasRuntime)
    }

    func testStopSessionInterrupts429SleepReadyRaceAndReconnectWithoutClobberingIdle() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        // A. Interrupt during HTTP 429 cooldown sleep: tunnel #4 must never spawn and state stays .idle.
        let stopRunner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 0, stdout: "", stderr: "")
        }
        let recorder429 = LockedRecorder()
        let factory429 = MockTunnelFactory(
            recorder: recorder429,
            spawnHandler: { id, _, _, handle in
                if id == 1 {
                    handle.emitOutput("[colab] Session READY.\n")
                    handle.finish(exitCode: 0)
                } else if id == 2 {
                    handle.emitOutput("[colab] Credentials propagated. Resuming mount...\n")
                    handle.finish(exitCode: 0)
                } else if id == 3 {
                    handle.emitOutput("[colab] Already-active SSH session (HTTP 429): pass --force\n")
                    handle.finish(exitCode: 1)
                }
            }
        )
        let orch429 = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: factory429,
            commandRunner: stopRunner,
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in false },
            browserOpener: MockBrowserOpener(),
            reconnectCooldownSeconds: 0.25,
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        let start429Task = Task { @MainActor in
            await orch429.startSession(gpu: .default)
        }
        let entered429Sleep = await waitUntil(timeoutSeconds: 2.0) {
            orch429.logs.contains { $0.contains("Detected HTTP 429 SSH limit") }
        }
        XCTAssertTrue(entered429Sleep)

        await orch429.stopSession()
        await start429Task.value
        try await Task.sleep(nanoseconds: 280_000_000)

        let state429 = await orch429.state
        let runtime429 = await orch429.hasActiveRemoteRuntime
        XCTAssertEqual(state429, .idle)
        XCTAssertFalse(runtime429)
        XCTAssertEqual(recorder429.spawnedCommands.count, 3)

        // B. Interrupt during .ready readiness race: .ready must never resurrect after stopSession().
        let browserOpener = MockBrowserOpener()
        let recorderRace = LockedRecorder()
        let factoryRace = MockTunnelFactory(recorder: recorderRace)
        let orchRace = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: factoryRace,
            commandRunner: stopRunner,
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in true },
            browserOpener: browserOpener,
            readinessPollIntervalSeconds: 0.08,
            autoOpenBrowserOnReady: true
        )

        let reattachTask = Task { @MainActor in
            await orchRace.reattachSession(ColabSessionRecord(id: "comfy-app", gpu: "T4", status: "running", source: .cli))
        }
        let enteredBootstrapping = await waitUntil(timeoutSeconds: 2.0) {
            if case .bootstrapping = orchRace.state { return true }
            return false
        }
        XCTAssertTrue(enteredBootstrapping)

        await orchRace.stopSession()
        await reattachTask.value
        try await Task.sleep(nanoseconds: 120_000_000)

        let stateRace = await orchRace.state
        let runtimeRace = await orchRace.hasActiveRemoteRuntime
        XCTAssertEqual(stateRace, .idle)
        XCTAssertFalse(runtimeRace)
        XCTAssertTrue(browserOpener.openedURLs.isEmpty)

        // C. Interrupt during final reconnect attempt: .error("Mất kết nối...") must not clobber .idle.
        let factoryReconnect = MockTunnelFactory()
        let orchReconnect = await ColabOrchestrator(
            ptyRunner: factoryReconnect,
            commandRunner: stopRunner,
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in false },
            browserOpener: MockBrowserOpener(),
            reconnectCooldownSeconds: 0.08,
            reconnectAttemptTimeoutSeconds: 0.25,
            readinessPollIntervalSeconds: 0.05,
            maxReconnectAttempts: 1,
            autoOpenBrowserOnReady: false
        )
        await orchReconnect.seedReadyStateForTesting(localPort: 8188)

        let reconnectTask = Task { @MainActor in
            await orchReconnect.handleUnexpectedTunnelDisconnect()
        }
        let enteredReconnect = await waitUntil(timeoutSeconds: 2.0) {
            if case .reconnecting(1, 1) = orchReconnect.state { return true }
            return false
        }
        XCTAssertTrue(enteredReconnect)

        await orchReconnect.stopSession()
        await reconnectTask.value
        try await Task.sleep(nanoseconds: 120_000_000)

        let stateReconnect = await orchReconnect.state
        let runtimeReconnect = await orchReconnect.hasActiveRemoteRuntime
        XCTAssertEqual(stateReconnect, .idle)
        XCTAssertFalse(runtimeReconnect)
    }

    func testConcurrentStartReattachDuringPreFlightAndConcurrentStopDoNotDuplicate() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let recorder = LockedRecorder()
        let commandRunner = MockCommandRunner { _, arguments, _ in
            if arguments.first == "stop" {
                Thread.sleep(forTimeInterval: 0.04)
            }
            return PreFlightCommandResult(exitCode: 0, stdout: "", stderr: "")
        }
        let discovery = AsyncSessionDiscovery(
            sessions: [ColabSessionRecord(id: "comfy-app", gpu: "T4", status: "running", source: .sessionsJson)]
        ) { _, _ in
            try? await Task.sleep(nanoseconds: 70_000_000)
            return true
        }
        let ptyFactory = MockTunnelFactory(recorder: recorder)

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: commandRunner,
            portProbe: MockPortProber(availablePorts: [8188]),
            sessionDiscovery: discovery,
            healthProbe: MockHealthProbe { _ in true },
            browserOpener: MockBrowserOpener(),
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        let record = ColabSessionRecord(id: "comfy-app", gpu: "T4", status: "running", source: .sessionsJson)
        let firstReattach = Task { @MainActor in
            await orchestrator.reattachSession(record)
        }

        // Wait until first reattachSession is suspended in .preFlight (inside verifySessionAlive).
        let inPreFlight = await waitUntil(timeoutSeconds: 2.0) {
            orchestrator.state == .preFlight
        }
        XCTAssertTrue(inPreFlight)

        // Concurrent startSession & reattachSession must both be ignored while preFlight is in flight.
        async let concurrentStart: Void = orchestrator.startSession(gpu: .default)
        async let concurrentReattach: Void = orchestrator.reattachSession(record)
        _ = await (concurrentStart, concurrentReattach, firstReattach.value)

        XCTAssertEqual(recorder.spawnedCommands.count, 1)
        let readyState = await orchestrator.state
        XCTAssertEqual(readyState, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))

        // Concurrent stopSession calls coalesce onto one in-flight stop task and invoke `colab stop -s` once.
        async let stop1: Void = orchestrator.stopSession()
        async let stop2: Void = orchestrator.stopSession()
        _ = await (stop1, stop2)

        let finalState = await orchestrator.state
        XCTAssertEqual(finalState, .idle)
        let stopInvocations = commandRunner.invocations.filter { $0.arguments == ["stop", "-s", "comfy-app"] }
        XCTAssertEqual(stopInvocations.count, 1)
    }

    func testBootstrappingColabOAuthRestoresBootstrappingAndAppliesSubsequentStages() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let recorder = LockedRecorder()
        let ptyFactory = MockTunnelFactory(
            recorder: recorder,
            inputHandler: { id, input, handle in
                if id == 1 && input == "reattach-oauth-code\n" {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(10)) {
                        handle.emitOutput("[COMFYCOLAB_STAGE:CUSTOM_NODES]\n")
                    }
                }
            },
            spawnHandler: { id, _, _, handle in
                if id == 1 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput(
                            "To authorize colab-cli, visit this URL in any browser:\n\n  https://accounts.google.com/o/oauth2/auth?client_id=764&token_usage=remote\n\nAfter approving, Google will display an authorization code.\nEnter the authorization code: "
                        )
                    }
                }
            }
        )

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in
                recorder.events.contains("comfy-ready")
            },
            browserOpener: MockBrowserOpener(),
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        let reattachTask = Task { @MainActor in
            await orchestrator.reattachSession(ColabSessionRecord(id: "comfy-app", gpu: "T4", status: "running", source: .cli))
        }

        let waitingAuth = await waitUntil(timeoutSeconds: 2.0) {
            if case .waitingForColabAuth = orchestrator.state { return true }
            return false
        }
        XCTAssertTrue(waitingAuth)

        await orchestrator.submitAuthInput("reattach-oauth-code")
        let restoredBootstrapping = await orchestrator.state
        XCTAssertEqual(restoredBootstrapping, .bootstrapping(stage: .REPO_SYNC, progress: BootstrapStage.REPO_SYNC.progress))

        let reachedCustomNodes = await waitUntil(timeoutSeconds: 2.0) {
            orchestrator.state == .bootstrapping(stage: .CUSTOM_NODES, progress: BootstrapStage.CUSTOM_NODES.progress)
        }
        XCTAssertTrue(reachedCustomNodes)

        let firstHandle = try XCTUnwrap(ptyFactory.spawnedHandles.first)
        firstHandle.emitOutput("[COMFYCOLAB_STAGE:READY]\n")
        // Trigger health probe readiness by recording marker event
        recorder.appendEvent("comfy-ready")
        await reattachTask.value

        let finalState = await orchestrator.state
        XCTAssertEqual(finalState, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
    }

    func testTelemetryMonitorAndIdleWatchdogStronglyRetainedWithoutRetainCycle() async {
        final class WeakBox: @unchecked Sendable {
            weak var monitor: InlineTelemetryMonitor?
            weak var watchdog: InlineIdleWatchdog?
        }
        let weakBox = WeakBox()

        var orchestrator: ColabOrchestrator? = await MainActor.run {
            let monitor = InlineTelemetryMonitor()
            let watchdog = InlineIdleWatchdog()
            weakBox.monitor = monitor
            weakBox.watchdog = watchdog
            return ColabOrchestrator(
                ptyRunner: MockTunnelFactory(),
                commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
                telemetryMonitor: monitor,
                idleWatchdog: watchdog,
                autoOpenBrowserOnReady: false
            )
        }

        // Monitors constructed inline must remain strongly retained inside ColabOrchestrator.
        XCTAssertNotNil(weakBox.monitor)
        XCTAssertNotNil(weakBox.watchdog)

        await orchestrator?.seedReadyStateForTesting(localPort: 8188)

        let startedURLs = await MainActor.run { weakBox.monitor?.startedURLs ?? [] }
        let configuredMinutes = await MainActor.run { weakBox.watchdog?.configuredMinutes ?? [] }
        XCTAssertEqual(startedURLs, [URL(string: "http://127.0.0.1:8188")!])
        XCTAssertEqual(configuredMinutes, [AppSettings.defaultIdleStopMinutes])

        let sample = TelemetrySnapshot(
            gpuName: "Tesla T4",
            vramUsedBytes: 1_000,
            vramTotalBytes: 16_000,
            ramUsedBytes: 2_000,
            ramTotalBytes: 32_000,
            queueRunningCount: 0,
            queuePendingCount: 0,
            idleSeconds: 60
        )
        await MainActor.run {
            weakBox.monitor?.emitSnapshot(sample)
        }

        let currentTelemetry = await orchestrator?.telemetry
        let recorded = await MainActor.run { weakBox.watchdog?.recordedSnapshots ?? [] }
        XCTAssertEqual(currentTelemetry, sample)
        XCTAssertEqual(recorded.count, 1)
        XCTAssertEqual(recorded.first?.0, sample)
        XCTAssertEqual(recorded.first?.1, false)

        await orchestrator?.stopSession()
        let stopCount = await MainActor.run { weakBox.monitor?.stopCount ?? 0 }
        let resetCount = await MainActor.run { weakBox.watchdog?.resetCount ?? 0 }
        XCTAssertEqual(stopCount, 1)
        XCTAssertEqual(resetCount, 1)

        orchestrator = nil
        XCTAssertNil(weakBox.monitor)
        XCTAssertNil(weakBox.watchdog)
    }

    func testStaleSessionsJsonVerifyFalseAbortsReattachAndTelemetry3FailuresTriggerReconnect() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let recorder = LockedRecorder()
        let staleRecord = ColabSessionRecord(id: "stale-session", gpu: "T4", status: "running", source: .sessionsJson)
        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(recorder: recorder),
            portProbe: MockPortProber(availablePorts: [8188]),
            sessionDiscovery: MockSessionDiscovery(sessions: [staleRecord], statusResult: false),
            healthProbe: MockHealthProbe { _ in true },
            browserOpener: MockBrowserOpener(),
            reconnectCooldownSeconds: 0.01,
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.checkExistingSessions()
        let discoveredBefore = await orchestrator.existingSessions
        XCTAssertEqual(discoveredBefore, [staleRecord])

        await orchestrator.reattachSession(staleRecord)
        let afterStaleState = await orchestrator.state
        let discoveredAfter = await orchestrator.existingSessions
        let hasRuntimeAfterStale = await orchestrator.hasActiveRemoteRuntime
        if case .error = afterStaleState {
            // Expected error when stale sessions.json entry fails verifySessionAlive
        } else {
            XCTFail("Expected .error when verifySessionAlive returns false, got \(afterStaleState)")
        }
        XCTAssertTrue(discoveredAfter.isEmpty)
        XCTAssertFalse(hasRuntimeAfterStale)
        XCTAssertTrue(recorder.spawnedCommands.isEmpty)

        // Verify 2 consecutive telemetry failures do NOT reconnect, while 3 failures trigger reconnect with --force.
        await orchestrator.seedReadyStateForTesting(localPort: 8188)
        await orchestrator.handleTelemetryPollFailure(consecutiveFailures: 2)
        XCTAssertEqual(recorder.spawnedCommands.count, 1)

        await orchestrator.handleTelemetryPollFailure(consecutiveFailures: 3)
        XCTAssertEqual(recorder.spawnedCommands.count, 2)
        XCTAssertTrue(recorder.spawnedCommands[1].arguments.contains { $0.contains("--force") })
        let reconnectedState = await orchestrator.state
        XCTAssertEqual(reconnectedState, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
    }

    func testRestartFromDriveMountTimeoutErrorStopsOldVMAndProceedsUnlessPreemptedByExternalStop() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        // Part A: Restarting via startSession(gpu:) from .error(.driveMountTimeout) runs `colab stop -s` first, then reaches .ready.
        let recorder = LockedRecorder()
        let commandRunner = MockCommandRunner { _, arguments, _ in
            if arguments.first == "stop" {
                recorder.appendEvent("stop-cli")
            }
            return PreFlightCommandResult(exitCode: 0, stdout: "", stderr: "")
        }
        let ptyFactory = MockTunnelFactory(
            recorder: recorder,
            onSpawn: { id in recorder.appendEvent("spawn-\(id)") },
            spawnHandler: { id, _, _, handle in
                switch id {
                case 1:
                    handle.emitOutput("[colab] Session READY.\n")
                    handle.finish(exitCode: 0)
                case 2:
                    // First drivemount hangs on prompt and times out to .error(.driveMountTimeout).
                    handle.emitOutput("[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\nhttps://accounts.google.com/o/oauth2/v2/auth?scope=drive\n[colab] Opened the authorization page in your default browser.\nPress Enter after you have granted access... ")
                case 3:
                    handle.emitOutput("[colab] Session READY.\n")
                    handle.finish(exitCode: 0)
                case 4:
                    handle.emitOutput("[colab] Credentials propagated. Resuming mount...\n")
                    handle.finish(exitCode: 0)
                case 5:
                    handle.emitOutput("[COMFYCOLAB_STAGE:READY]\n")
                default:
                    break
                }
            }
        )

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: commandRunner,
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in recorder.spawnedCommands.count >= 5 },
            browserOpener: MockBrowserOpener(),
            driveAuthTimeoutSeconds: 0.05,
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.startSession(gpu: .default)
        let timedOutState = await orchestrator.state
        let runtimeAfterTimeout = await orchestrator.hasActiveRemoteRuntime
        XCTAssertEqual(timedOutState, .error(.driveMountTimeout))
        XCTAssertTrue(runtimeAfterTimeout)

        // Restart from .error(.driveMountTimeout) while hasActiveRemoteRuntime == true.
        await orchestrator.startSession(gpu: .default)
        let recoveredState = await orchestrator.state
        let runtimeAfterRestart = await orchestrator.hasActiveRemoteRuntime
        XCTAssertEqual(recoveredState, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
        XCTAssertTrue(runtimeAfterRestart)
        XCTAssertEqual(commandRunner.invocations.map(\.arguments), [["stop", "-s", "comfy-app"]])
        XCTAssertEqual(recorder.events, ["spawn-1", "spawn-2", "stop-cli", "spawn-3", "spawn-4", "spawn-5"])

        // Part B: Concurrent external stopSession() during restart teardown preempts the restart cleanly.
        let preemptRecorder = LockedRecorder()
        let preemptStopRunner = MockCommandRunner { _, arguments, _ in
            if arguments.first == "stop" {
                Thread.sleep(forTimeInterval: 0.06)
                preemptRecorder.appendEvent("stop-cli-finished")
            }
            return PreFlightCommandResult(exitCode: 0, stdout: "", stderr: "")
        }
        let preemptFactory = MockTunnelFactory(
            recorder: preemptRecorder,
            spawnHandler: { id, _, _, handle in
                if id == 1 {
                    handle.emitOutput("[colab] Session READY.\n")
                    handle.finish(exitCode: 0)
                } else if id == 2 {
                    handle.emitOutput("[colab] REQUIRED: Google Drive Authorization needed.\nPlease visit:\nhttps://accounts.google.com/o/oauth2/v2/auth?scope=drive\n[colab] Opened the authorization page in your default browser.\nPress Enter after you have granted access... ")
                }
            }
        )

        let preemptOrch = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: preemptFactory,
            commandRunner: preemptStopRunner,
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in true },
            browserOpener: MockBrowserOpener(),
            driveAuthTimeoutSeconds: 0.05,
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        await preemptOrch.startSession(gpu: .default)
        let preemptInitialError = await preemptOrch.state
        XCTAssertEqual(preemptInitialError, .error(.driveMountTimeout))

        let restartTask = Task { @MainActor in
            await preemptOrch.startSession(gpu: .default)
        }
        let enteredStopping = await waitUntil(timeoutSeconds: 2.0) {
            preemptOrch.state == .stopping
        }
        XCTAssertTrue(enteredStopping)

        await preemptOrch.stopSession()
        await restartTask.value

        let finalPreemptState = await preemptOrch.state
        let finalPreemptRuntime = await preemptOrch.hasActiveRemoteRuntime
        XCTAssertEqual(finalPreemptState, .idle)
        XCTAssertFalse(finalPreemptRuntime)
        XCTAssertEqual(preemptStopRunner.invocations.count, 1)
        XCTAssertEqual(preemptRecorder.spawnedCommands.count, 2)
    }

    func testStopExistingSessionHappyPathMutualExclusionAndErrorPaths() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        // A. Happy path + mutual exclusion against concurrent startSession / reattachSession / duplicate stopExistingSession.
        let stopRecorder = LockedRecorder()
        let record = ColabSessionRecord(id: "stale-other", gpu: "T4", status: "running", source: .cli)
        let ptyFactory = MockTunnelFactory()
        let runner = MockCommandRunner { _, arguments, _ in
            if arguments == ["stop", "-s", "stale-other"] {
                stopRecorder.appendEvent("stop-entered")
                Thread.sleep(forTimeInterval: 0.08)
                return PreFlightCommandResult(exitCode: 0, stdout: "Stopped", stderr: "")
            }
            return PreFlightCommandResult(exitCode: 0, stdout: "", stderr: "")
        }
        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: runner,
            sessionDiscovery: MockSessionDiscovery(sessions: [record]),
            autoOpenBrowserOnReady: false
        )

        await orchestrator.checkExistingSessions()
        let beforeStop = await orchestrator.existingSessions
        XCTAssertEqual(beforeStop, [record])

        let stopTask = Task { @MainActor in
            await orchestrator.stopExistingSession(record)
        }
        let enteredStop = await waitUntil(timeoutSeconds: 2.0) {
            stopRecorder.events.contains("stop-entered") && orchestrator.stoppingExistingSessionID == "stale-other"
        }
        XCTAssertTrue(enteredStop)

        // Concurrent startSession, reattachSession, and duplicate stopExistingSession must be ignored.
        async let concurrentStart: Void = orchestrator.startSession(gpu: .default)
        async let concurrentReattach: Void = orchestrator.reattachSession(record)
        async let duplicateStop: Void = orchestrator.stopExistingSession(record)
        _ = await (concurrentStart, concurrentReattach, duplicateStop, stopTask.value)

        let afterHappyState = await orchestrator.state
        let afterHappySessions = await orchestrator.existingSessions
        let afterHappyStoppingID = await orchestrator.stoppingExistingSessionID
        XCTAssertEqual(afterHappyState, .idle)
        XCTAssertTrue(afterHappySessions.isEmpty)
        XCTAssertNil(afterHappyStoppingID)
        XCTAssertTrue(ptyFactory.spawnedHandles.isEmpty)
        XCTAssertEqual(runner.invocations.filter { $0.arguments == ["stop", "-s", "stale-other"] }.count, 1)

        // B. Error path: non-zero `colab stop` failure transitions to .error and clears stoppingExistingSessionID.
        let badRecord = ColabSessionRecord(id: "bad-session", gpu: "L4", status: "running", source: .cli)
        let failingRunner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 1, stdout: "", stderr: "permission denied")
        }
        let failingOrch = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: failingRunner,
            sessionDiscovery: MockSessionDiscovery(sessions: [badRecord]),
            autoOpenBrowserOnReady: false
        )
        await failingOrch.checkExistingSessions()
        await failingOrch.stopExistingSession(badRecord)

        let errState = await failingOrch.state
        let errSessions = await failingOrch.existingSessions
        let errStoppingID = await failingOrch.stoppingExistingSessionID
        XCTAssertEqual(errState, .error(.unknown(detail: "colab stop failed: permission denied")))
        XCTAssertEqual(errSessions, [badRecord])
        XCTAssertNil(errStoppingID)

        // C. Generation/token ownership: stopSession() preemption prevents stale stopExistingSession failure from clobbering .idle.
        let preemptRunner = MockCommandRunner { _, _, _ in
            Thread.sleep(forTimeInterval: 0.09)
            return PreFlightCommandResult(exitCode: 1, stdout: "", stderr: "late failure")
        }
        let preemptOrch = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: preemptRunner,
            sessionDiscovery: MockSessionDiscovery(sessions: [badRecord]),
            autoOpenBrowserOnReady: false
        )
        await preemptOrch.checkExistingSessions()
        let slowStopExisting = Task { @MainActor in
            await preemptOrch.stopExistingSession(badRecord)
        }
        let enteredPreempt = await waitUntil(timeoutSeconds: 2.0) {
            preemptOrch.stoppingExistingSessionID == "bad-session"
        }
        XCTAssertTrue(enteredPreempt)

        await preemptOrch.stopSession()
        await slowStopExisting.value
        let preemptedState = await preemptOrch.state
        let preemptedStoppingID = await preemptOrch.stoppingExistingSessionID
        XCTAssertEqual(preemptedState, .idle)
        XCTAssertNil(preemptedStoppingID)

        // D. Missing `colab` binary sets .error(.cliMissing) and preserves canForceStopRemoteRuntime on failed stopSession().
        let missingDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("MissingCLI-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: missingDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: missingDir) }
        let missingPreFlight = PreFlightService(
            homeDirectory: missingDir,
            extraSearchDirectories: [],
            standardSearchDirectories: [],
            environmentPath: nil
        )
        let missingCLIOrch = await ColabOrchestrator(
            preFlightService: missingPreFlight,
            ptyRunner: MockTunnelFactory(),
            sessionDiscovery: MockSessionDiscovery(sessions: [badRecord]),
            autoOpenBrowserOnReady: false
        )
        await missingCLIOrch.stopExistingSession(badRecord)
        let cliErrState = await missingCLIOrch.state
        let cliStoppingID = await missingCLIOrch.stoppingExistingSessionID
        XCTAssertEqual(cliErrState, .error(.cliMissing))
        XCTAssertNil(cliStoppingID)

        // Failed stopSession() from .ready preserves canForceStopRemoteRuntime == true for Quit guard.
        let stopFailOrch = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: failingRunner,
            autoOpenBrowserOnReady: false
        )
        await stopFailOrch.seedReadyStateForTesting(localPort: 8188)
        let invocationsBefore = failingRunner.invocations.count
        await stopFailOrch.stopExistingSession(badRecord)
        XCTAssertEqual(failingRunner.invocations.count, invocationsBefore)

        await stopFailOrch.stopSession()
        let stopFailState = await stopFailOrch.state
        let stillArmed = await stopFailOrch.canForceStopRemoteRuntime
        XCTAssertEqual(stopFailState, .error(.unknown(detail: "colab stop failed: permission denied")))
        XCTAssertTrue(stillArmed)
    }

    func testRefreshIdleWatchdogConfigurationAppliesWhenReadyOrReconnectingAndIgnoresWhenIdle() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let watchdog = await MainActor.run { InlineIdleWatchdog() }
        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in false },
            idleWatchdog: watchdog,
            reconnectCooldownSeconds: 0.15,
            reconnectAttemptTimeoutSeconds: 0.30,
            readinessPollIntervalSeconds: 0.05,
            maxReconnectAttempts: 1,
            autoOpenBrowserOnReady: false
        )

        // Ignored while .idle.
        await MainActor.run {
            orchestrator.settings.idleStopMinutes = 45
            orchestrator.refreshIdleWatchdogConfiguration()
        }
        let idleConfigs = await MainActor.run { watchdog.configuredMinutes }
        XCTAssertEqual(idleConfigs, [])

        // Applies updated timeout when .ready via non-resetting updateLimitMinutes.
        await orchestrator.seedReadyStateForTesting(localPort: 8188)
        await MainActor.run {
            orchestrator.settings.idleStopMinutes = 10
            orchestrator.refreshIdleWatchdogConfiguration()
        }
        let readyConfigs = await MainActor.run { watchdog.configuredMinutes }
        let readyUpdated = await MainActor.run { watchdog.updatedLimitMinutes }
        XCTAssertEqual(readyConfigs, [45])
        XCTAssertEqual(readyUpdated, [10])

        // Also applies updated timeout while .reconnecting without resetting idle state.
        let reconnectTask = Task { @MainActor in
            await orchestrator.handleUnexpectedTunnelDisconnect()
        }
        let enteredReconnect = await waitUntil(timeoutSeconds: 2.0) {
            if case .reconnecting = orchestrator.state { return true }
            return false
        }
        XCTAssertTrue(enteredReconnect)

        await MainActor.run {
            orchestrator.settings.idleStopMinutes = 30
            orchestrator.refreshIdleWatchdogConfiguration()
        }
        let reconnectConfigs = await MainActor.run { watchdog.configuredMinutes }
        let reconnectUpdated = await MainActor.run { watchdog.updatedLimitMinutes }
        XCTAssertEqual(reconnectConfigs, [45])
        XCTAssertEqual(reconnectUpdated, [10, 30])

        await orchestrator.stopSession()
        await reconnectTask.value
    }

    func testIdleWatchdogPreservesIdleSecondsAcrossReconnectAndSettingsRefreshWithoutCountingGap() async {
        let recorder = LockedRecorder()
        let ptyFactory = MockTunnelFactory(recorder: recorder)
        let monitor = await MainActor.run { InlineTelemetryMonitor() }
        let watchdog = await MainActor.run { IdleWatchdog() }

        let orchestrator = await ColabOrchestrator(
            ptyRunner: ptyFactory,
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in true },
            browserOpener: MockBrowserOpener(),
            telemetryMonitor: monitor,
            idleWatchdog: watchdog,
            reconnectCooldownSeconds: 0.02,
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.seedReadyStateForTesting(localPort: 8188)
        let t0 = Date(timeIntervalSince1970: 20_000)
        let makeSnap: @Sendable (TimeInterval) -> TelemetrySnapshot = { offset in
            TelemetrySnapshot(
                gpuName: "Tesla T4",
                vramUsedBytes: 1_000,
                vramTotalBytes: 16_000,
                ramUsedBytes: 1_000,
                ramTotalBytes: 32_000,
                queueRunningCount: 0,
                queuePendingCount: 0,
                idleSeconds: 0,
                fetchedAt: t0.addingTimeInterval(offset)
            )
        }

        await MainActor.run {
            monitor.emitSnapshot(makeSnap(0))
            monitor.emitSnapshot(makeSnap(400))
        }
        let idleBeforeReconnect = await MainActor.run { watchdog.idleSeconds }
        XCTAssertEqual(idleBeforeReconnect, 400, accuracy: 0.1)

        // Disconnect and reconnect while updating settings mid-reconnect.
        let reconnectTask = Task { @MainActor in
            await orchestrator.handleUnexpectedTunnelDisconnect()
        }
        let enteredReconnect = await waitUntil(timeoutSeconds: 2.0) {
            if case .reconnecting = orchestrator.state { return true }
            return false
        }
        XCTAssertTrue(enteredReconnect)

        let pausedDuringReconnect = await MainActor.run { watchdog.isPaused }
        XCTAssertTrue(pausedDuringReconnect)

        await MainActor.run {
            orchestrator.settings.idleStopMinutes = 30
            orchestrator.refreshIdleWatchdogConfiguration()
        }
        let idleMidReconnect = await MainActor.run { watchdog.idleSeconds }
        XCTAssertEqual(idleMidReconnect, 400, accuracy: 0.1)

        await reconnectTask.value
        let readyAgain = await orchestrator.state
        let pausedAfterReconnect = await MainActor.run { watchdog.isPaused }
        let idleAfterReconnect = await MainActor.run { watchdog.idleSeconds }
        XCTAssertEqual(readyAgain, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
        XCTAssertFalse(pausedAfterReconnect)
        XCTAssertEqual(idleAfterReconnect, 400, accuracy: 0.1)

        // First snapshot after reconnect has a large gap (1600s) which must not be added.
        await MainActor.run {
            monitor.emitSnapshot(makeSnap(2_000))
        }
        let idleAfterFirstPostReconnectSnap = await MainActor.run { watchdog.idleSeconds }
        XCTAssertEqual(idleAfterFirstPostReconnectSnap, 400, accuracy: 0.1)

        // Next connected snapshot adds only its 100s delta.
        await MainActor.run {
            monitor.emitSnapshot(makeSnap(2_100))
        }
        let idleAfterSecondSnap = await MainActor.run { watchdog.idleSeconds }
        XCTAssertEqual(idleAfterSecondSnap, 500, accuracy: 0.1)

        // Editing Settings while .ready also preserves accumulated idleSeconds.
        await MainActor.run {
            orchestrator.settings.idleStopMinutes = 25
            orchestrator.refreshIdleWatchdogConfiguration()
        }
        let idleAfterReadySettingsEdit = await MainActor.run { watchdog.idleSeconds }
        XCTAssertEqual(idleAfterReadySettingsEdit, 500, accuracy: 0.1)
    }

    func testStaleControlSocketRemovedBeforeMasterSSHSpawnOnStartAndReconnect() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let sessionName = "stale-\(UUID().uuidString.prefix(8).lowercased())"
        let controlPath = SSHCommandBuilder.defaultControlPath(sessionName: sessionName)
        defer { try? FileManager.default.removeItem(atPath: controlPath) }

        // Pre-create stale socket file simulating an unclean crash from an earlier process.
        XCTAssertTrue(FileManager.default.createFile(atPath: controlPath, contents: Data("stale-sock".utf8)))
        XCTAssertTrue(FileManager.default.fileExists(atPath: controlPath))

        let recorder = LockedRecorder()
        let ptyFactory = MockTunnelFactory(
            recorder: recorder,
            spawnHandler: { id, _, arguments, handle in
                if arguments.contains("ControlMaster=auto") {
                    let existsAtSpawn = FileManager.default.fileExists(atPath: controlPath)
                    recorder.appendEvent("spawn-\(id)-exists:\(existsAtSpawn)")
                }
                if id == 1 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput("[COMFYCOLAB_STAGE:READY]\n")
                    }
                }
            }
        )

        var settings = AppSettings.default
        settings.sessionName = sessionName
        let orchestrator = await ColabOrchestrator(
            settings: settings,
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            portProbe: MockPortProber(availablePorts: [8188]),
            healthProbe: MockHealthProbe { _ in true },
            browserOpener: MockBrowserOpener(),
            reconnectCooldownSeconds: 0.02,
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.reattachSession(ColabSessionRecord(id: sessionName, gpu: "T4", status: "running", source: .cli))
        let stateAfterReattach = await orchestrator.state
        XCTAssertEqual(stateAfterReattach, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
        XCTAssertTrue(recorder.events.contains("spawn-1-exists:false"))

        // Re-plant stale file before reconnect to verify terminateActiveTunnelIfNeeded + pre-spawn unlinks it.
        XCTAssertTrue(FileManager.default.createFile(atPath: controlPath, contents: Data("stale-sock-2".utf8)))
        await orchestrator.handleUnexpectedTunnelDisconnect()

        let stateAfterReconnect = await orchestrator.state
        XCTAssertEqual(stateAfterReconnect, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
        XCTAssertTrue(recorder.events.contains("spawn-2-exists:false"))

        await orchestrator.stopSession()
        XCTAssertFalse(FileManager.default.fileExists(atPath: controlPath))
    }

    func testRunModelDownloadUsesControlMasterSocketAndRedactsAllSecrets() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let recorder = LockedRecorder()
        let ptyFactory = MockTunnelFactory(
            recorder: recorder,
            spawnHandler: { id, _, _, handle in
                if id == 2 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(25)) {
                        handle.emitOutput("🚀 Downloading https://civitai.com/api/download/models/123?token=url'secret\n")
                        handle.emitOutput("CIVITAI_API_KEY='civ'\\''secret' HF_TOKEN='hf'\\''secret'\n")
                        handle.emitOutput("🎉 Tải xuống thành công!\n")
                        handle.finish(exitCode: 0)
                    }
                }
            }
        )

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            autoOpenBrowserOnReady: false
        )

        // Non-.ready state must reject without spawning any ssh command.
        let sampleRequest = ModelDownloadRequest(
            mode: .single,
            url: "https://civitai.com/api/download/models/123?token=url'secret",
            folder: "loras",
            customFilename: "style.safetensors",
            civitaiApiKey: "civ'secret",
            hfToken: "hf'secret",
            skipExisting: true
        )
        do {
            try await orchestrator.runModelDownload(sampleRequest)
            XCTFail("Expected non-.ready runModelDownload to throw")
        } catch let error as ModelDownloadError {
            XCTAssertEqual(error, .sessionNotReady)
        }
        XCTAssertTrue(recorder.spawnedCommands.isEmpty)

        await orchestrator.seedReadyStateForTesting(localPort: 8188, sessionName: "comfy-app")
        XCTAssertEqual(recorder.spawnedCommands.count, 1)

        try await orchestrator.runModelDownload(sampleRequest)

        // Must spawn /usr/bin/ssh using ControlMaster=no & ControlPath, never `colab ssh --proxy-mode`.
        XCTAssertEqual(recorder.spawnedCommands.count, 2)
        let downloadSpawn = recorder.spawnedCommands[1]
        XCTAssertEqual(downloadSpawn.executable, SSHCommandBuilder.sshExecutableURL.path)
        XCTAssertTrue(downloadSpawn.arguments.contains("ControlMaster=no"))
        XCTAssertTrue(downloadSpawn.arguments.contains("ControlPath=\(SSHCommandBuilder.defaultControlPath(sessionName: "comfy-app"))"))
        XCTAssertFalse(downloadSpawn.arguments.contains { $0.contains("ProxyCommand") })
        XCTAssertFalse(downloadSpawn.arguments.contains { $0.contains("--proxy-mode") })
        XCTAssertFalse(downloadSpawn.arguments.contains { $0.contains("colab ssh") })

        let isDownloadingAfter = await orchestrator.isDownloadingModel
        let finalState = await orchestrator.state
        let logsSnapshot = await orchestrator.logs
        let downloadLogsSnapshot = await orchestrator.modelDownloadLogs
        XCTAssertFalse(isDownloadingAfter)
        XCTAssertEqual(finalState, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))

        let joinedLogs = (logsSnapshot + downloadLogsSnapshot).joined(separator: "\n")
        for leaked in ["civ'secret", "hf'secret", "url'secret", "secret"] {
            XCTAssertFalse(joinedLogs.contains(leaked), "Found leaked secret '\(leaked)' in logs: \(joinedLogs)")
        }
        XCTAssertTrue(joinedLogs.contains("Tải xuống thành công"))
    }

    func testRunModelDownloadGuardsConcurrentDownloadsHandlesFailureAndStopSessionCancellation() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let recorder = LockedRecorder()
        let ptyFactory = MockTunnelFactory(recorder: recorder)
        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            autoOpenBrowserOnReady: false
        )

        await orchestrator.seedReadyStateForTesting(localPort: 8188, sessionName: "comfy-app")
        let req = ModelDownloadRequest(
            mode: .single,
            url: "https://example.com/model.safetensors",
            folder: "checkpoints",
            civitaiApiKey: "top'secret",
            skipExisting: true
        )

        // 1. Start first download and verify concurrent second call is rejected cleanly.
        let firstTask = Task { @MainActor in
            try await orchestrator.runModelDownload(req)
        }
        let startedFirst = await waitUntil(timeoutSeconds: 2.0) {
            orchestrator.isDownloadingModel && ptyFactory.spawnedHandles.count == 2
        }
        XCTAssertTrue(startedFirst)

        do {
            try await orchestrator.runModelDownload(req)
            XCTFail("Expected concurrent runModelDownload to throw")
        } catch let error as ModelDownloadError {
            XCTAssertEqual(error, .downloadAlreadyInProgress)
        }
        XCTAssertEqual(ptyFactory.spawnedHandles.count, 2)

        // Fail first download with non-zero exit code and ensure session stays .ready.
        let firstDownloadHandle = ptyFactory.spawnedHandles[1]
        firstDownloadHandle.emitOutput("❌ Download failed for token=top'secret\n")
        firstDownloadHandle.finish(exitCode: 1)

        do {
            try await firstTask.value
            XCTFail("Expected commandFailed error")
        } catch let error as ModelDownloadError {
            guard case .commandFailed(let exitCode, let detail) = error else {
                return XCTFail("Expected commandFailed, got \(error)")
            }
            XCTAssertEqual(exitCode, 1)
            XCTAssertFalse(detail.contains("top'secret"))
            XCTAssertFalse(detail.contains("secret"))
        }

        let stateAfterFailure = await orchestrator.state
        let downloadingAfterFailure = await orchestrator.isDownloadingModel
        XCTAssertEqual(stateAfterFailure, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
        XCTAssertFalse(downloadingAfterFailure)

        // 2. Start second download and verify stopSession() cancels it cleanly without clobbering .idle.
        let secondTask = Task { @MainActor in
            try await orchestrator.runModelDownload(req)
        }
        let startedSecond = await waitUntil(timeoutSeconds: 2.0) {
            orchestrator.isDownloadingModel && ptyFactory.spawnedHandles.count == 3
        }
        XCTAssertTrue(startedSecond)

        await orchestrator.stopSession()

        do {
            try await secondTask.value
            XCTFail("Expected cancellation when stopSession() interrupts download")
        } catch let error as ModelDownloadError {
            XCTAssertEqual(error, .cancelled)
        }

        let stateAfterStop = await orchestrator.state
        let downloadingAfterStop = await orchestrator.isDownloadingModel
        XCTAssertEqual(stateAfterStop, .idle)
        XCTAssertFalse(downloadingAfterStop)
    }

    func testCancelModelDownloadPreservesReadySessionState() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let ptyFactory = MockTunnelFactory()
        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            autoOpenBrowserOnReady: false
        )

        await orchestrator.seedReadyStateForTesting(localPort: 8188, sessionName: "comfy-app")
        let req = ModelDownloadRequest(
            mode: .single,
            url: "https://example.com/model.safetensors",
            folder: "checkpoints"
        )

        let task = Task { @MainActor in
            try await orchestrator.runModelDownload(req)
        }
        let started = await waitUntil(timeoutSeconds: 2.0) {
            orchestrator.isDownloadingModel && ptyFactory.spawnedHandles.count == 2
        }
        XCTAssertTrue(started)

        await orchestrator.cancelModelDownload()

        do {
            try await task.value
            XCTFail("Expected cancelModelDownload to throw .cancelled")
        } catch let error as ModelDownloadError {
            XCTAssertEqual(error, .cancelled)
        }

        let stateAfterCancel = await orchestrator.state
        let downloadingAfterCancel = await orchestrator.isDownloadingModel
        XCTAssertEqual(stateAfterCancel, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
        XCTAssertFalse(downloadingAfterCancel)
    }

    func testSignInToColabAndSignOutLifecycle() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let authURLString = "https://accounts.google.com/o/oauth2/auth?client_id=764&token_usage=remote"
        let mockAuth = MockAuthService(initialStatus: .signedOut)
        let browserOpener = MockBrowserOpener()
        let sessionRecord = ColabSessionRecord(id: "comfy-app", gpu: "L4", status: "running", source: .cli)
        let discovery = MockSessionDiscovery(sessions: [sessionRecord])

        let ptyFactory = MockTunnelFactory(
            inputHandler: { _, input, handle in
                XCTAssertEqual(input, "oauth-code-123\n")
                mockAuth.setStatus(.signedIn(email: "user@example.com", provider: "oauth2", expiresIn: "58m", usageSummary: nil))
                handle.emitOutput("Authenticated.\n")
                handle.finish(exitCode: 0)
            },
            spawnHandler: { _, _, args, handle in
                if args == ["whoami"] {
                    handle.emitOutput("To authorize colab-cli, visit this URL in any browser:\n\n  \(authURLString)\n\nEnter the authorization code: ")
                }
            }
        )

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            sessionDiscovery: discovery,
            authService: mockAuth,
            browserOpener: browserOpener,
            autoOpenBrowserOnReady: false
        )

        let signInTask = Task { @MainActor in
            await orchestrator.signInToColab()
        }

        let prompted = await waitUntil(timeoutSeconds: 2.0) {
            if case .waitingForColabAuth = orchestrator.state {
                return orchestrator.isSigningIn
            }
            return false
        }
        XCTAssertTrue(prompted)
        XCTAssertEqual(browserOpener.openedURLs.first?.absoluteString, authURLString)

        await MainActor.run {
            orchestrator.submitAuthInput("oauth-code-123")
        }
        await signInTask.value

        let finalState = await orchestrator.state
        let authStatus = await orchestrator.authStatus
        let existing = await orchestrator.existingSessions
        let signingIn = await orchestrator.isSigningIn
        XCTAssertEqual(finalState, .idle)
        XCTAssertFalse(signingIn)
        XCTAssertEqual(authStatus, .signedIn(email: "user@example.com", provider: "oauth2", expiresIn: "58m", usageSummary: nil))
        XCTAssertEqual(existing, [sessionRecord])

        await orchestrator.signOutOfColab()
        let signedOutStatus = await orchestrator.authStatus
        let existingAfterSignOut = await orchestrator.existingSessions
        XCTAssertEqual(signedOutStatus, .signedOut)
        XCTAssertTrue(existingAfterSignOut.isEmpty)
        XCTAssertEqual(mockAuth.signOutCount, 1)
    }

    func testCancelColabSignInRestoresIdleAndSignedOutState() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let authURLString = "https://accounts.google.com/o/oauth2/auth?client_id=764&token_usage=remote"
        let mockAuth = MockAuthService(initialStatus: .signedOut)
        let ptyFactory = MockTunnelFactory(
            spawnHandler: { _, _, args, handle in
                if args == ["whoami"] {
                    handle.emitOutput("To authorize colab-cli, visit this URL in any browser:\n\n  \(authURLString)\n\nEnter the authorization code: ")
                }
            }
        )

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            authService: mockAuth,
            browserOpener: MockBrowserOpener(),
            autoOpenBrowserOnReady: false
        )

        let signInTask = Task { @MainActor in
            await orchestrator.signInToColab()
        }

        let prompted = await waitUntil(timeoutSeconds: 2.0) {
            if case .waitingForColabAuth = orchestrator.state {
                return orchestrator.isSigningIn
            }
            return false
        }
        XCTAssertTrue(prompted)

        await orchestrator.cancelColabSignIn()
        await signInTask.value

        let stateAfterCancel = await orchestrator.state
        let signingInAfterCancel = await orchestrator.isSigningIn
        let authAfterCancel = await orchestrator.authStatus
        let canForceStop = await orchestrator.canForceStopRemoteRuntime
        XCTAssertEqual(stateAfterCancel, .idle)
        XCTAssertFalse(signingInAfterCancel)
        XCTAssertEqual(authAfterCancel, .signedOut)
        XCTAssertFalse(canForceStop)
    }

    func testStopSessionDuringProvisioningSkipsColabStopAndClearsQuitGuard() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let cmdRunner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 0)
        }
        let ptyFactory = MockTunnelFactory(
            spawnHandler: { _, _, args, handle in
                if args.first == "connect" {
                    handle.emitOutput("[colab] Creating new session...\n")
                }
            }
        )

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: cmdRunner,
            browserOpener: MockBrowserOpener(),
            autoOpenBrowserOnReady: false
        )

        let startTask = Task { @MainActor in
            await orchestrator.startSession(gpu: .default)
        }

        let enteredProvisioning = await waitUntil(timeoutSeconds: 2.0) {
            if case .provisioning = orchestrator.state {
                return true
            }
            return false
        }
        XCTAssertTrue(enteredProvisioning)
        let forceStopDuringProvisioning = await orchestrator.canForceStopRemoteRuntime
        XCTAssertFalse(forceStopDuringProvisioning)

        await orchestrator.stopSession()
        await startTask.value

        let finalState = await orchestrator.state
        let forceStopAfterStop = await orchestrator.canForceStopRemoteRuntime
        XCTAssertEqual(finalState, .idle)
        XCTAssertFalse(forceStopAfterStop)
        XCTAssertFalse(cmdRunner.invocations.contains { $0.arguments.first == "stop" })
    }

    func testCheckExistingSessionsSkipsDiscoveryWhenSignedOutWithoutSessionsFile() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let discovery = CountingSessionDiscovery(sessions: [
            ColabSessionRecord(id: "comfy-app", gpu: "L4", status: "running", source: .cli)
        ])
        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            sessionDiscovery: discovery,
            authService: MockAuthService(initialStatus: .signedOut),
            autoOpenBrowserOnReady: false
        )

        await orchestrator.refreshAuthStatus()
        let sessionsPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/colab-cli/sessions.json").path
        if !FileManager.default.fileExists(atPath: sessionsPath) {
            await orchestrator.checkExistingSessions()
            let existing = await orchestrator.existingSessions
            XCTAssertTrue(existing.isEmpty)
            XCTAssertEqual(discovery.discoverCallCount, 0)
        }
    }

    func testRefreshAuthStatusSavesActiveTokenAndPopulatesSavedAccountsAndComputeUsage() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let usage = ColabComputeUsage(balance: 84.5, usageRatePerHour: 1.5, activeAssignments: 1)
        let mockAuth = MockAuthService(
            initialStatus: .signedIn(email: "alice@example.com", provider: "oauth2", expiresIn: "58m", usageSummary: nil)
        )
        mockAuth.setComputeUsage(usage)
        let vault = MockAccountVault(activeSessionMarker: "alice-session")
        let store = InMemorySavedAccountStore()

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            sessionDiscovery: MockSessionDiscovery(sessions: []),
            authService: mockAuth,
            browserOpener: MockBrowserOpener(),
            autoOpenBrowserOnReady: false,
            accountVault: vault,
            accountStore: store
        )

        await orchestrator.refreshAuthStatus()

        let currentUsage = await orchestrator.computeUsage
        let savedAccounts = await orchestrator.savedAccounts
        let hasToken = await vault.hasStoredToken(forEmail: "alice@example.com", colabBinaryURL: fixture.colabURL)
        XCTAssertEqual(currentUsage, usage)
        XCTAssertTrue(hasToken)
        XCTAssertEqual(vault.saveCalls, ["alice@example.com"])
        XCTAssertEqual(savedAccounts.count, 1)
        XCTAssertEqual(savedAccounts.first?.email, "alice@example.com")
        XCTAssertEqual(savedAccounts.first?.lastBalance ?? 0, 84.5, accuracy: 0.001)
        XCTAssertEqual(savedAccounts.first?.lastActiveAssignments, 1)
    }

    func testSwitchToAccountSwapsTokensAndSessionsAndBlocksDuringActiveRuntime() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let alice = SavedColabAccount(email: "alice@example.com", lastUsedAt: Date())
        let bob = SavedColabAccount(email: "bob@example.com", lastUsedAt: Date().addingTimeInterval(-60))
        let mockAuth = MockAuthService(
            initialStatus: .signedIn(email: "alice@example.com", provider: "oauth2", expiresIn: "58m", usageSummary: nil)
        )
        mockAuth.setComputeUsage(ColabComputeUsage(balance: 90, usageRatePerHour: 0, activeAssignments: 0))

        let vault = MockAccountVault(
            initialTokens: ["alice@example.com", "bob@example.com"],
            initialStashedSessions: ["bob@example.com": "bob-session"],
            activeSessionMarker: "alice-session",
            onRestoreToken: { email in
                mockAuth.setStatus(.signedIn(email: email, provider: "oauth2", expiresIn: "59m", usageSummary: nil))
                mockAuth.setComputeUsage(ColabComputeUsage(balance: 210, usageRatePerHour: 2.0, activeAssignments: 1))
            }
        )
        let store = InMemorySavedAccountStore(initialAccounts: [alice, bob])
        let discovery = MockSessionDiscovery(sessions: [
            ColabSessionRecord(id: "bob-comfy", gpu: "A100", status: "running", source: .cli)
        ])

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            sessionDiscovery: discovery,
            authService: mockAuth,
            browserOpener: MockBrowserOpener(),
            autoOpenBrowserOnReady: false,
            accountVault: vault,
            accountStore: store
        )

        // Switching must be blocked while a Colab runtime is active.
        await orchestrator.seedReadyStateForTesting(localPort: 8188, sessionName: "alice-comfy")
        await orchestrator.switchToAccount(bob)
        let blockedError = await orchestrator.accountActionError
        XCTAssertNotNil(blockedError)
        XCTAssertTrue(vault.restoreCalls.isEmpty)

        // Fresh idle orchestrator performs full atomic swap.
        let idleOrchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            sessionDiscovery: discovery,
            authService: mockAuth,
            browserOpener: MockBrowserOpener(),
            autoOpenBrowserOnReady: false,
            accountVault: vault,
            accountStore: store
        )
        await idleOrchestrator.refreshAuthStatus()
        await idleOrchestrator.switchToAccount(bob)

        let switchedStatus = await idleOrchestrator.authStatus
        let switchedUsage = await idleOrchestrator.computeUsage
        let switchedErr = await idleOrchestrator.accountActionError
        XCTAssertNil(switchedErr)
        XCTAssertEqual(switchedStatus.email, "bob@example.com")
        XCTAssertEqual(switchedUsage?.balance ?? 0, 210, accuracy: 0.001)
        XCTAssertEqual(vault.restoreCalls, ["bob@example.com"])
        XCTAssertEqual(vault.activeSessionMarker, "bob-session")
        XCTAssertEqual(vault.stashedSession(forEmail: "alice@example.com"), "alice-session")
    }

    func testAddAnotherAccountPreservesBothAndCancelRollsBack() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let authURLString = "https://accounts.google.com/o/oauth2/auth?client_id=764&token_usage=remote"
        let mockAuth = MockAuthService(
            initialStatus: .signedIn(email: "alice@example.com", provider: "oauth2", expiresIn: "58m", usageSummary: nil)
        )
        mockAuth.setComputeUsage(ColabComputeUsage(balance: 40, usageRatePerHour: 0, activeAssignments: 0))

        let vault = MockAccountVault(activeSessionMarker: "alice-session")
        let store = InMemorySavedAccountStore()
        let ptyFactory = MockTunnelFactory(
            inputHandler: { _, input, handle in
                XCTAssertEqual(input, "bob-oauth-code\n")
                mockAuth.setStatus(.signedIn(email: "bob@example.com", provider: "oauth2", expiresIn: "59m", usageSummary: nil))
                mockAuth.setComputeUsage(ColabComputeUsage(balance: 150, usageRatePerHour: 0, activeAssignments: 0))
                handle.emitOutput("Authenticated.\n")
                handle.finish(exitCode: 0)
            },
            spawnHandler: { _, _, args, handle in
                if args == ["whoami"] {
                    handle.emitOutput("To authorize colab-cli, visit this URL in any browser:\n\n  \(authURLString)\n\nEnter the authorization code: ")
                }
            }
        )

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            sessionDiscovery: MockSessionDiscovery(sessions: []),
            authService: mockAuth,
            browserOpener: MockBrowserOpener(),
            autoOpenBrowserOnReady: false,
            accountVault: vault,
            accountStore: store
        )

        await orchestrator.refreshAuthStatus()

        let addTask = Task { @MainActor in
            await orchestrator.addAnotherAccount()
        }
        let prompted = await waitUntil(timeoutSeconds: 2.0) {
            if case .waitingForColabAuth = orchestrator.state {
                return orchestrator.isSigningIn
            }
            return false
        }
        XCTAssertTrue(prompted)
        await MainActor.run {
            orchestrator.submitAuthInput("bob-oauth-code")
        }
        await addTask.value

        let statusAfterAdd = await orchestrator.authStatus
        let savedAfterAdd = await orchestrator.savedAccounts
        XCTAssertEqual(statusAfterAdd.email, "bob@example.com")
        XCTAssertEqual(Set(savedAfterAdd.map(\.email)), Set(["alice@example.com", "bob@example.com"]))

        // Cancel path on a fresh orchestrator rolls back to the previously signed-in account.
        let rollbackAuth = MockAuthService(
            initialStatus: .signedIn(email: "alice@example.com", provider: "oauth2", expiresIn: "58m", usageSummary: nil)
        )
        let rollbackVault = MockAccountVault(
            activeSessionMarker: "alice-rollback-session",
            onRestoreToken: { email in
                rollbackAuth.setStatus(.signedIn(email: email, provider: "oauth2", expiresIn: "58m", usageSummary: nil))
            }
        )
        let cancelPTY = MockTunnelFactory(
            spawnHandler: { _, _, args, handle in
                if args == ["whoami"] {
                    handle.emitOutput("To authorize colab-cli, visit this URL in any browser:\n\n  \(authURLString)\n\nEnter the authorization code: ")
                }
            }
        )
        let rollbackOrchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: cancelPTY,
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            sessionDiscovery: MockSessionDiscovery(sessions: []),
            authService: rollbackAuth,
            browserOpener: MockBrowserOpener(),
            autoOpenBrowserOnReady: false,
            accountVault: rollbackVault,
            accountStore: InMemorySavedAccountStore()
        )

        await rollbackOrchestrator.refreshAuthStatus()

        let cancelTask = Task { @MainActor in
            await rollbackOrchestrator.addAnotherAccount()
        }
        let cancelPrompted = await waitUntil(timeoutSeconds: 2.0) {
            if case .waitingForColabAuth = rollbackOrchestrator.state {
                return rollbackOrchestrator.isSigningIn
            }
            return false
        }
        XCTAssertTrue(cancelPrompted)
        await rollbackOrchestrator.cancelColabSignIn()
        await cancelTask.value

        let statusAfterCancel = await rollbackOrchestrator.authStatus
        XCTAssertEqual(statusAfterCancel.email, "alice@example.com")
        XCTAssertEqual(rollbackVault.restoreCalls, ["alice@example.com"])
        XCTAssertEqual(rollbackVault.activeSessionMarker, "alice-rollback-session")
    }

    func testRemoveSavedAccountDeletesVaultDataAndSignsOutActiveAccount() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let alice = SavedColabAccount(email: "alice@example.com", lastUsedAt: Date())
        let bob = SavedColabAccount(email: "bob@example.com", lastUsedAt: Date().addingTimeInterval(-60))
        let mockAuth = MockAuthService(
            initialStatus: .signedIn(email: "alice@example.com", provider: "oauth2", expiresIn: "58m", usageSummary: nil)
        )
        mockAuth.setComputeUsage(ColabComputeUsage(balance: 40, usageRatePerHour: 1.0, activeAssignments: 1))
        let vault = MockAccountVault(
            initialTokens: ["alice@example.com", "bob@example.com"],
            initialStashedSessions: ["alice@example.com": "alice-s", "bob@example.com": "bob-s"],
            activeSessionMarker: "alice-s"
        )
        let store = InMemorySavedAccountStore(initialAccounts: [alice, bob])

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            sessionDiscovery: MockSessionDiscovery(sessions: []),
            authService: mockAuth,
            browserOpener: MockBrowserOpener(),
            autoOpenBrowserOnReady: false,
            accountVault: vault,
            accountStore: store
        )

        await orchestrator.refreshAuthStatus()
        await orchestrator.removeSavedAccount(alice)

        let remaining = await orchestrator.savedAccounts
        let status = await orchestrator.authStatus
        let usage = await orchestrator.computeUsage
        XCTAssertEqual(remaining.map(\.email), ["bob@example.com"])
        XCTAssertEqual(vault.deleteCalls, ["alice@example.com"])
        XCTAssertNil(vault.stashedSession(forEmail: "alice@example.com"))
        XCTAssertEqual(mockAuth.signOutCount, 1)
        XCTAssertEqual(status, .signedOut)
        XCTAssertNil(usage)
    }

    func testBootstrapSkipsHealthProbesUntilLaunchingOrReattachedStage() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let recorder = LockedRecorder()
        let healthProbe = MockHealthProbe { _ in true }
        let ptyFactory = MockTunnelFactory(
            recorder: recorder,
            spawnHandler: { id, _, _, handle in
                if id == 1 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput("[colab] Session READY.\n")
                        handle.finish(exitCode: 0)
                    }
                } else if id == 2 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput("Mounted at /content/drive\n")
                        handle.finish(exitCode: 0)
                    }
                } else if id == 3 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput("[COMFYCOLAB_STAGE:REPO_SYNC]\n[COMFYCOLAB_STAGE:CUSTOM_NODES]\n")
                    }
                }
            }
        )

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            portProbe: MockPortProber(availablePorts: [8188]),
            sessionDiscovery: MockSessionDiscovery(sessions: []),
            healthProbe: healthProbe,
            browserOpener: MockBrowserOpener(),
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        let startTask = Task { @MainActor in
            await orchestrator.startSession(gpu: .default)
        }

        let reachedCustomNodes = await waitUntil(timeoutSeconds: 2.0) {
            orchestrator.state == .bootstrapping(stage: .CUSTOM_NODES, progress: BootstrapStage.CUSTOM_NODES.progress)
        }
        XCTAssertTrue(reachedCustomNodes)

        // Sleep longer than readinessPollIntervalSeconds to prove probe loop stays gated.
        try? await Task.sleep(nanoseconds: 80_000_000)
        XCTAssertTrue(healthProbe.checkedURLs.isEmpty, "Health probes must stay gated before LAUNCHING/READY/REATTACHED")

        let handles = ptyFactory.spawnedHandles
        XCTAssertGreaterThanOrEqual(handles.count, 3)
        handles[2].emitOutput("[COMFYCOLAB_STAGE:LAUNCHING]\n")

        await startTask.value
        let readyState = await orchestrator.state
        XCTAssertEqual(readyState, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
        XCTAssertFalse(healthProbe.checkedURLs.isEmpty)
    }

    func testTailscaleHybridCapturesDirectURLAndClearsOnStop() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let keyStore = InMemoryTailscaleAuthKeyStore(initialKey: "tskey-auth-keychain-secret")
        let ptyFactory = MockTunnelFactory(
            spawnHandler: { id, _, _, handle in
                if id == 1 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput("[colab] Session READY.\n")
                        handle.finish(exitCode: 0)
                    }
                } else if id == 2 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput("Mounted at /content/drive\n")
                        handle.finish(exitCode: 0)
                    }
                } else if id == 3 {
                    DispatchQueue.global().asyncAfter(deadline: .now() + .milliseconds(5)) {
                        handle.emitOutput(
                            "[COMFYCOLAB_STAGE:LAUNCHING]\n[COMFYCOLAB_TAILSCALE_URL:https://colab-comfy.tail999.ts.net]\n[COMFYCOLAB_STAGE:READY]\n"
                        )
                    }
                }
            }
        )

        var settings = AppSettings.default
        settings.enableTailscaleHybrid = true
        settings.tailscaleHostname = "colab-comfy"
        settings.preferTailscaleWorkspaceURL = true

        let orchestrator = await ColabOrchestrator(
            settings: settings,
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            portProbe: MockPortProber(availablePorts: [8188]),
            sessionDiscovery: MockSessionDiscovery(sessions: []),
            healthProbe: MockHealthProbe { _ in true },
            browserOpener: MockBrowserOpener(),
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false,
            tailscaleKeyStore: keyStore
        )

        let hasKey = await orchestrator.hasTailscaleAuthKey
        XCTAssertTrue(hasKey)

        await orchestrator.startSession(gpu: .default)

        let capturedURL = await orchestrator.tailscaleURL
        let preferredURL = await orchestrator.preferredWorkspaceURL
        XCTAssertEqual(capturedURL, URL(string: "https://colab-comfy.tail999.ts.net")!)
        XCTAssertEqual(preferredURL, URL(string: "https://colab-comfy.tail999.ts.net")!)

        let spawnedBootstrapArgs = ptyFactory.recorder.spawnedCommands.last?.arguments.joined(separator: " ") ?? ""
        XCTAssertTrue(spawnedBootstrapArgs.contains("--enable-tailscale 1"))
        XCTAssertTrue(spawnedBootstrapArgs.contains("TAILSCALE_AUTHKEY="))

        await orchestrator.stopSession()
        let clearedURL = await orchestrator.tailscaleURL
        let clearedPreferred = await orchestrator.preferredWorkspaceURL
        XCTAssertNil(clearedURL)
        XCTAssertNil(clearedPreferred)
    }

    func testStopExistingSessionUsesOrphanedEndpointAndSkipsOrphanReattach() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let orphan = ColabSessionRecord(
            id: "m-s-orphan123",
            endpoint: "m-s-orphan123",
            gpu: "T4",
            status: "running",
            source: .cli,
            isOrphaned: true
        )
        let runner = MockCommandRunner { _, arguments, _ in
            PreFlightCommandResult(exitCode: 0, stdout: "Stopped \(arguments.last ?? "")", stderr: "")
        }
        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: runner,
            sessionDiscovery: MockSessionDiscovery(sessions: [orphan]),
            autoOpenBrowserOnReady: false
        )

        await orchestrator.checkExistingSessions()
        let initial = await orchestrator.existingSessions
        XCTAssertEqual(initial, [orphan])

        // Re-attaching an orphaned `[?]` server assignment must be ignored cleanly without spawning SSH.
        await orchestrator.reattachSession(orphan)
        let stateAfterOrphanReattach = await orchestrator.state
        XCTAssertEqual(stateAfterOrphanReattach, .idle)

        await orchestrator.stopExistingSession(orphan)
        let remaining = await orchestrator.existingSessions
        XCTAssertTrue(remaining.isEmpty)
        XCTAssertEqual(runner.invocations.map(\.arguments), [["stop", "-s", "m-s-orphan123"]])
    }

    func testStopAllSessionsTerminatesNamedAndOrphanedAndAuditsRemainingAssignments() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        actor DynamicSessionDiscovery: SessionDiscovering {
            private var queues: [[ColabSessionRecord]]

            init(responses: [[ColabSessionRecord]]) {
                self.queues = responses
            }

            func discoverSessions(colabBinaryURL: URL?) async throws -> [ColabSessionRecord] {
                guard !queues.isEmpty else { return [] }
                return queues.removeFirst()
            }
        }

        let named = ColabSessionRecord(id: "comfy-app", endpoint: "m-s-main1", gpu: "L4", status: "running", source: .cli)
        let orphan = ColabSessionRecord(id: "m-s-orphan2", endpoint: "m-s-orphan2", gpu: "T4", status: "running", source: .cli, isOrphaned: true)

        let discovery = DynamicSessionDiscovery(responses: [
            [named, orphan],
            [],
            [],
        ])
        let mockAuth = MockAuthService(
            initialStatus: .signedIn(email: "user@example.com", provider: "oauth2", expiresIn: "58m", usageSummary: nil)
        )
        mockAuth.setComputeUsage(
            ColabComputeUsage(balance: 48.5, usageRatePerHour: 0.0, activeAssignments: 0)
        )
        let runner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 0, stdout: "[colab] Stopped.", stderr: "")
        }

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: runner,
            sessionDiscovery: discovery,
            authService: mockAuth,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.refreshAuthStatus()
        await orchestrator.seedReadyStateForTesting(sessionName: "comfy-app")
        await orchestrator.stopAllSessions()

        let stopCommands = runner.invocations.map(\.arguments)
        XCTAssertTrue(stopCommands.contains(["stop", "--all"]))
        XCTAssertTrue(stopCommands.contains(["stop", "-s", "m-s-orphan2"]))

        let afterState = await orchestrator.state
        let afterCanForce = await orchestrator.canForceStopRemoteRuntime
        let afterSessions = await orchestrator.existingSessions
        let verification = await orchestrator.lastStopVerification
        XCTAssertEqual(afterState, .idle)
        XCTAssertFalse(afterCanForce)
        XCTAssertTrue(afterSessions.isEmpty)
        if case .verifiedClear(let count, let balance, _) = verification {
            XCTAssertGreaterThanOrEqual(count, 2)
            XCTAssertEqual(balance, 48.5)
        } else {
            XCTFail("Expected .verifiedClear verification, got \(String(describing: verification))")
        }

        // Now verify `verifyNoActiveSessions()` flags remaining assignments from `colab usage`.
        mockAuth.setComputeUsage(
            ColabComputeUsage(balance: 48.0, usageRatePerHour: 1.97, activeAssignments: 1)
        )
        await orchestrator.verifyNoActiveSessions()
        let remainingVerification = await orchestrator.lastStopVerification
        if case .remainingActive(let sessionsCount, let assignmentsCount, let burnRate, _) = remainingVerification {
            XCTAssertEqual(sessionsCount, 0)
            XCTAssertEqual(assignmentsCount, 1)
            XCTAssertEqual(burnRate, 1.97)
        } else {
            XCTFail("Expected .remainingActive verification, got \(String(describing: remainingVerification))")
        }

        await orchestrator.dismissStopVerification()
        let dismissed = await orchestrator.lastStopVerification
        XCTAssertNil(dismissed)
    }

    func testProvisioningFailureDiscoversOrphanedSessionsAndArmsForceStop() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let orphan = ColabSessionRecord(
            id: "m-s-orphan503",
            endpoint: "m-s-orphan503",
            gpu: "A100",
            status: "running",
            source: .cli,
            isOrphaned: true
        )
        let ptyFactory = MockTunnelFactory(spawnHandler: { id, _, _, handle in
            if id == 1 {
                handle.emitOutput("Backend returned HTTP 503\n")
                handle.finish(exitCode: 1)
            }
        })

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: MockCommandRunner { _, _, _ in
                PreFlightCommandResult(exitCode: 0, stdout: "", stderr: "")
            },
            sessionDiscovery: MockSessionDiscovery(sessions: [orphan]),
            autoOpenBrowserOnReady: false
        )

        await orchestrator.startSession(gpu: GPUConfig(gpuType: .a100, highMem: true))

        let state = await orchestrator.state
        let existing = await orchestrator.existingSessions
        let canForceStop = await orchestrator.canForceStopRemoteRuntime
        XCTAssertEqual(state, .error(.gpuUnavailable(gpu: .a100, detail: "Backend returned HTTP 503")))
        XCTAssertEqual(existing, [orphan])
        XCTAssertTrue(canForceStop)
    }

    func testCleanupOrphanedSessionsAndRetryStopsAllThenProvisions() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        actor DynamicSessionDiscovery: SessionDiscovering {
            private var responses: [[ColabSessionRecord]]

            init(responses: [[ColabSessionRecord]]) {
                self.responses = responses
            }

            func discoverSessions(colabBinaryURL: URL?) async throws -> [ColabSessionRecord] {
                guard !responses.isEmpty else { return [] }
                return responses.removeFirst()
            }
        }

        let orphan = ColabSessionRecord(
            id: "m-s-orphan99",
            endpoint: "m-s-orphan99",
            gpu: "L4",
            status: "running",
            source: .cli,
            isOrphaned: true
        )
        let recorder = LockedRecorder()
        let ptyFactory = MockTunnelFactory(recorder: recorder, spawnHandler: { id, _, _, handle in
            if id == 1 || id == 2 {
                handle.finish(exitCode: 0)
            } else if id == 3 {
                handle.emitOutput("[COMFYCOLAB_STAGE:READY]\n")
            }
        })
        let commandRunner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 0, stdout: "[colab] Stopped.", stderr: "")
        }

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: ptyFactory,
            commandRunner: commandRunner,
            portProbe: MockPortProber(availablePorts: [8188]),
            sessionDiscovery: DynamicSessionDiscovery(responses: [
                [orphan],
                [orphan],
                [],
            ]),
            healthProbe: MockHealthProbe { _ in true },
            readinessPollIntervalSeconds: 0.01,
            autoOpenBrowserOnReady: false
        )

        await orchestrator.checkExistingSessions()
        await orchestrator.cleanupOrphanedSessionsAndRetry(gpu: GPUConfig(gpuType: .l4, highMem: true), mode: .comfyUI)

        let stopCommands = commandRunner.invocations.map(\.arguments)
        XCTAssertTrue(stopCommands.contains(["stop", "--all"]))
        XCTAssertTrue(stopCommands.contains(["stop", "-s", "m-s-orphan99"]))

        XCTAssertEqual(recorder.spawnedCommands.first?.arguments, ["new", "-s", "comfy-app", "--gpu", "L4"])
        let finalState = await orchestrator.state
        XCTAssertEqual(finalState, .ready(localURL: URL(string: "http://127.0.0.1:8188")!))
    }

    func testSwitchToAccountRollsBackKeychainTokenWhenRestoreSessionsThrows() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let alice = SavedColabAccount(email: "alice@example.com", lastUsedAt: Date())
        let bob = SavedColabAccount(email: "bob@example.com", lastUsedAt: Date().addingTimeInterval(-60))
        let mockAuth = MockAuthService(
            initialStatus: .signedIn(email: "alice@example.com", provider: "oauth2", expiresIn: "58m", usageSummary: nil)
        )
        let vault = MockAccountVault(
            initialTokens: ["alice@example.com", "bob@example.com"],
            initialStashedSessions: ["bob@example.com": "bob-session"],
            activeSessionMarker: "alice-session",
            onRestoreToken: { email in
                mockAuth.setStatus(.signedIn(email: email, provider: "oauth2", expiresIn: "59m", usageSummary: nil))
            },
            restoreSessionsError: NSError(
                domain: "ColabAccountVaultTest",
                code: 19,
                userInfo: [NSLocalizedDescriptionKey: "Simulated sessions restore failure"]
            )
        )
        let store = InMemorySavedAccountStore(initialAccounts: [alice, bob])
        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            sessionDiscovery: MockSessionDiscovery(sessions: []),
            authService: mockAuth,
            browserOpener: MockBrowserOpener(),
            autoOpenBrowserOnReady: false,
            accountVault: vault,
            accountStore: store
        )

        await orchestrator.refreshAuthStatus()
        await orchestrator.switchToAccount(bob)

        let actionError = await orchestrator.accountActionError
        let authStatus = await orchestrator.authStatus
        XCTAssertEqual(actionError, "Simulated sessions restore failure")
        XCTAssertEqual(vault.restoreCalls, ["bob@example.com", "alice@example.com"])
        XCTAssertEqual(authStatus.email, "alice@example.com")
        XCTAssertEqual(vault.activeSessionMarker, "alice-session")
    }

    func testAppendLogAssignsMonotonicLogEntryIDsAcrossTrimming() async throws {
        let fixture = try makePreFlightFixture()
        defer { try? FileManager.default.removeItem(at: fixture.tmpDir) }

        let orchestrator = await ColabOrchestrator(
            preFlightService: fixture.preFlightService,
            ptyRunner: MockTunnelFactory(),
            commandRunner: MockCommandRunner { _, _, _ in PreFlightCommandResult(exitCode: 0) },
            sessionDiscovery: MockSessionDiscovery(sessions: []),
            authService: MockAuthService(),
            browserOpener: MockBrowserOpener(),
            autoOpenBrowserOnReady: false,
            maxLogEntries: 100
        )

        let initialLines = (1...105).map { "line-\($0)" }.joined(separator: "\n")
        await orchestrator.appendLog(initialLines)
        await orchestrator.appendLog("line-106")

        let logs = await orchestrator.logs
        let entries = await orchestrator.logEntries
        XCTAssertEqual(logs.count, 100)
        XCTAssertEqual(entries.count, 100)
        XCTAssertEqual(logs.first, "line-7")
        XCTAssertEqual(logs.last, "line-106")
        XCTAssertEqual(entries.map(\.id), Array(UInt64(7)...UInt64(106)))
        XCTAssertEqual(entries.map(\.text), logs)

        await orchestrator.clearLogs()
        await orchestrator.appendLog("fresh-line")
        let clearedEntries = await orchestrator.logEntries
        XCTAssertEqual(clearedEntries, [ColabOrchestrator.LogEntry(id: 107, text: "fresh-line")])
    }

    private func waitUntil(timeoutSeconds: TimeInterval, predicate: @escaping @MainActor () async -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeoutSeconds)
        while Date() < deadline {
            if await predicate() {
                return true
            }
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
        return false
    }
}
