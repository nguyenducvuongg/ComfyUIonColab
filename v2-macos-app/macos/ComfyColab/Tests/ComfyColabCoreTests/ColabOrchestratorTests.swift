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

private struct MockPortProber: PortProbing {
    let availablePorts: Set<Int>

    func isPortAvailable(_ port: Int) -> Bool {
        availablePorts.contains(port)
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
                ColabSessionRecord(id: "comfy-app", gpu: "T4", status: "running", source: .cli),
                ColabSessionRecord(id: "cpu-box", gpu: "CPU", status: "running", source: .cli)
            ]
        )

        // When `colab sessions` exits non-zero, fallback reads sessions.json cleanly.
        let failingRunner = MockCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 1, stdout: "", stderr: "temporary error")
        }
        let discoveryFallback = ColabSessionDiscovery(commandRunner: failingRunner, sessionsFileURL: sessionsJSONURL)
        let fallbackRecords = try await discoveryFallback.discoverSessions(colabBinaryURL: URL(fileURLWithPath: "/usr/local/bin/colab"))
        XCTAssertEqual(fallbackRecords.count, 2)
        XCTAssertTrue(fallbackRecords.contains(ColabSessionRecord(id: "comfy-app", gpu: "L4", status: "running", source: .sessionsJson)))
        XCTAssertTrue(fallbackRecords.contains(ColabSessionRecord(id: "cpu-fallback", gpu: nil, status: "running", source: .sessionsJson)))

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
            await orchestrator.startSession(gpu: GPUConfig(gpuType: .l4, highMem: true))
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
        XCTAssertEqual(recorder.spawnedCommands[0].arguments, ["new", "-s", "comfy-app", "--gpu", "L4", "--high-mem"])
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
