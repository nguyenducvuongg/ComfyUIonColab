import Darwin
import Foundation

/// Binary stdout/stderr result produced by a non-PTY SSH `ControlMaster` command execution.
public struct ControlMasterCommandResult: Equatable, Sendable {
    public let exitCode: Int32
    public let stdout: Data
    public let stderr: Data

    public init(exitCode: Int32, stdout: Data = Data(), stderr: Data = Data()) {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }

    public var stdoutString: String {
        String(data: stdout, encoding: .utf8) ?? ""
    }

    public var stderrString: String {
        String(data: stderr, encoding: .utf8) ?? ""
    }
}

/// Errors emitted while running or streaming commands over OpenSSH `ControlMaster`.
public enum ControlMasterError: Error, Equatable, LocalizedError, Sendable {
    case controlSocketUnavailable
    case timedOut(TimeInterval)
    case cancelled
    case spawnFailed(detail: String)
    case ioFailed(detail: String)

    public var errorDescription: String? {
        switch self {
        case .controlSocketUnavailable:
            return "Shared SSH ControlMaster socket is unavailable."
        case .timedOut(let seconds):
            return "ControlMaster command timed out after \(Int(seconds))s."
        case .cancelled:
            return "ControlMaster transfer was cancelled."
        case .spawnFailed(let detail):
            return "Failed to launch ControlMaster process: \(detail)"
        case .ioFailed(let detail):
            return "ControlMaster I/O error: \(detail)"
        }
    }
}

/// Abstracts non-PTY binary-safe command execution and streaming over an existing SSH `ControlMaster` socket.
public protocol ControlMasterExecuting: Sendable {
    func run(
        controlPath: String,
        remoteCommand: String,
        stdinData: Data?,
        timeoutSeconds: TimeInterval
    ) async throws -> ControlMasterCommandResult

    func streamStdout(
        controlPath: String,
        remoteCommand: String,
        destinationURL: URL,
        onBytesWritten: (@Sendable (Int64) -> Void)?
    ) async throws -> Int32

    func streamStdin(
        controlPath: String,
        remoteCommand: String,
        sourceProcessExecutable: URL,
        sourceArguments: [String],
        onBytesRead: (@Sendable (Int64) -> Void)?
    ) async throws -> ControlMasterCommandResult
}

public extension ControlMasterExecuting {
    func run(
        controlPath: String,
        remoteCommand: String,
        stdinData: Data? = nil,
        timeoutSeconds: TimeInterval = 30.0
    ) async throws -> ControlMasterCommandResult {
        try await run(
            controlPath: controlPath,
            remoteCommand: remoteCommand,
            stdinData: stdinData,
            timeoutSeconds: timeoutSeconds
        )
    }

    func streamStdout(
        controlPath: String,
        remoteCommand: String,
        destinationURL: URL,
        onBytesWritten: (@Sendable (Int64) -> Void)? = nil
    ) async throws -> Int32 {
        try await streamStdout(
            controlPath: controlPath,
            remoteCommand: remoteCommand,
            destinationURL: destinationURL,
            onBytesWritten: onBytesWritten
        )
    }

    func streamStdin(
        controlPath: String,
        remoteCommand: String,
        sourceProcessExecutable: URL,
        sourceArguments: [String],
        onBytesRead: (@Sendable (Int64) -> Void)? = nil
    ) async throws -> ControlMasterCommandResult {
        try await streamStdin(
            controlPath: controlPath,
            remoteCommand: remoteCommand,
            sourceProcessExecutable: sourceProcessExecutable,
            sourceArguments: sourceArguments,
            onBytesRead: onBytesRead
        )
    }
}

private final class LockedFlag: @unchecked Sendable {
    private let lock = NSLock()
    private var flag = false

    func set() {
        lock.lock()
        flag = true
        lock.unlock()
    }

    var value: Bool {
        lock.lock()
        defer { lock.unlock() }
        return flag
    }
}

private final class LockedErrorBox: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: Error?

    func set(_ error: Error) {
        lock.lock()
        stored = error
        lock.unlock()
    }

    var value: Error? {
        lock.lock()
        defer { lock.unlock() }
        return stored
    }
}

private final class DataAccumulator: @unchecked Sendable {
    private let lock = NSLock()
    private var buffer = Data()

    func append(_ data: Data) {
        lock.lock()
        buffer.append(data)
        lock.unlock()
    }

    func snapshot() -> Data {
        lock.lock()
        defer { lock.unlock() }
        return buffer
    }
}

@discardableResult
private func terminateProcessWithEscalation(
    _ process: Process,
    graceSeconds: TimeInterval
) -> DispatchWorkItem? {
    guard process.isRunning else { return nil }
    process.terminate()
    let pid = process.processIdentifier
    guard pid > 0 else { return nil }
    let delay = max(0.05, graceSeconds)
    let killItem = DispatchWorkItem {
        if process.isRunning {
            _ = Darwin.kill(pid, SIGKILL)
        }
    }
    DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + delay, execute: killItem)
    return killItem
}

private final class ProcessTerminationBox: @unchecked Sendable {
    private let lock = NSLock()
    private let sigkillGraceSeconds: TimeInterval
    private var processes: [Process] = []
    private var escalationWorkItems: [DispatchWorkItem] = []
    private var cancelled = false
    private var completed = false

    init(sigkillGraceSeconds: TimeInterval = 1.5) {
        self.sigkillGraceSeconds = max(0.05, sigkillGraceSeconds)
    }

    func register(_ process: Process) -> Bool {
        lock.lock()
        defer { lock.unlock() }
        if cancelled || completed {
            return false
        }
        processes.append(process)
        return true
    }

    func trackEscalation(_ item: DispatchWorkItem) {
        lock.lock()
        if completed {
            lock.unlock()
            item.cancel()
            return
        }
        escalationWorkItems.append(item)
        lock.unlock()
    }

    func cancelAll() {
        lock.lock()
        cancelled = true
        let active = processes
        processes.removeAll()
        let alreadyCompleted = completed
        lock.unlock()
        guard !alreadyCompleted else { return }
        for process in active where process.isRunning {
            if let item = terminateProcessWithEscalation(process, graceSeconds: sigkillGraceSeconds) {
                trackEscalation(item)
            }
        }
    }

    func clearEscalations() {
        lock.lock()
        completed = true
        let items = escalationWorkItems
        escalationWorkItems.removeAll()
        lock.unlock()
        for item in items {
            item.cancel()
        }
    }

    var wasCancelled: Bool {
        lock.lock()
        defer { lock.unlock() }
        return cancelled
    }
}

/// Default non-PTY `Foundation.Process` executor multiplexing commands through `/usr/bin/ssh` `ControlMaster`.
public struct SystemControlMasterExecutor: ControlMasterExecuting, Sendable {
    public typealias ArgumentBuilder = @Sendable (_ controlPath: String, _ remoteCommand: String) -> [String]

    public let executableURL: URL
    public let argumentBuilder: ArgumentBuilder
    public let validateControlSocketExists: Bool
    public let sigkillGraceSeconds: TimeInterval

    public init(
        executableURL: URL = SSHCommandBuilder.sshExecutableURL,
        validateControlSocketExists: Bool = true,
        sigkillGraceSeconds: TimeInterval = 1.5,
        argumentBuilder: @escaping ArgumentBuilder = { controlPath, remoteCommand in
            SSHCommandBuilder.buildControlCommandArguments(controlPath: controlPath, remoteCommand: remoteCommand)
        }
    ) {
        self.executableURL = executableURL
        self.validateControlSocketExists = validateControlSocketExists
        self.sigkillGraceSeconds = max(0.05, sigkillGraceSeconds)
        self.argumentBuilder = argumentBuilder
    }

    public func run(
        controlPath: String,
        remoteCommand: String,
        stdinData: Data?,
        timeoutSeconds: TimeInterval
    ) async throws -> ControlMasterCommandResult {
        try ensureControlSocketReady(controlPath: controlPath)

        let args = argumentBuilder(controlPath, remoteCommand)
        let terminationBox = ProcessTerminationBox(sigkillGraceSeconds: sigkillGraceSeconds)
        let grace = sigkillGraceSeconds

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    let process = Process()
                    process.executableURL = executableURL
                    process.arguments = args
                    process.environment = ProcessEnvironmentBuilder.mergedGUIEnvironment()

                    let stdoutPipe = Pipe()
                    let stderrPipe = Pipe()
                    process.standardOutput = stdoutPipe
                    process.standardError = stderrPipe

                    let stdinPipe: Pipe?
                    if stdinData != nil {
                        let pipe = Pipe()
                        process.standardInput = pipe
                        stdinPipe = pipe
                    } else {
                        process.standardInput = FileHandle.nullDevice
                        stdinPipe = nil
                    }

                    guard terminationBox.register(process) else {
                        continuation.resume(throwing: ControlMasterError.cancelled)
                        return
                    }

                    do {
                        try process.run()
                    } catch {
                        continuation.resume(throwing: ControlMasterError.spawnFailed(detail: error.localizedDescription))
                        return
                    }

                    let timeoutFlag = LockedFlag()
                    var timeoutWorkItem: DispatchWorkItem?
                    if timeoutSeconds > 0 {
                        let item = DispatchWorkItem {
                            timeoutFlag.set()
                            if let killItem = terminateProcessWithEscalation(process, graceSeconds: grace) {
                                terminationBox.trackEscalation(killItem)
                            }
                        }
                        timeoutWorkItem = item
                        DispatchQueue.global(qos: .utility).asyncAfter(
                            deadline: .now() + timeoutSeconds,
                            execute: item
                        )
                    }

                    let stdoutAcc = DataAccumulator()
                    let stderrAcc = DataAccumulator()
                    let ioGroup = DispatchGroup()

                    if let stdinPipe, let stdinData {
                        ioGroup.enter()
                        DispatchQueue.global(qos: .userInitiated).async {
                            defer { ioGroup.leave() }
                            let handle = stdinPipe.fileHandleForWriting
                            if !stdinData.isEmpty {
                                do {
                                    try handle.write(contentsOf: stdinData)
                                } catch {
                                    // Broken pipe if remote exited early; exit code will surface it.
                                }
                            }
                            try? handle.close()
                        }
                    }

                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        stdoutAcc.append(stdoutPipe.fileHandleForReading.readDataToEndOfFile())
                        ioGroup.leave()
                    }

                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        stderrAcc.append(stderrPipe.fileHandleForReading.readDataToEndOfFile())
                        ioGroup.leave()
                    }

                    process.waitUntilExit()
                    timeoutWorkItem?.cancel()
                    terminationBox.clearEscalations()
                    if timeoutFlag.value || terminationBox.wasCancelled || Task.isCancelled {
                        _ = ioGroup.wait(timeout: .now() + 0.25)
                    } else {
                        ioGroup.wait()
                    }

                    if terminationBox.wasCancelled || Task.isCancelled {
                        continuation.resume(throwing: ControlMasterError.cancelled)
                        return
                    }

                    if timeoutFlag.value {
                        continuation.resume(throwing: ControlMasterError.timedOut(timeoutSeconds))
                        return
                    }

                    continuation.resume(
                        returning: ControlMasterCommandResult(
                            exitCode: process.terminationStatus,
                            stdout: stdoutAcc.snapshot(),
                            stderr: stderrAcc.snapshot()
                        )
                    )
                }
            }
        } onCancel: {
            terminationBox.cancelAll()
        }
    }

    public func streamStdout(
        controlPath: String,
        remoteCommand: String,
        destinationURL: URL,
        onBytesWritten: (@Sendable (Int64) -> Void)?
    ) async throws -> Int32 {
        try ensureControlSocketReady(controlPath: controlPath)

        let args = argumentBuilder(controlPath, remoteCommand)
        let terminationBox = ProcessTerminationBox(sigkillGraceSeconds: sigkillGraceSeconds)
        let parentDir = destinationURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: parentDir, withIntermediateDirectories: true)

        let stagingURL = parentDir.appendingPathComponent(".\(destinationURL.lastPathComponent).download.\(UUID().uuidString)")
        FileManager.default.createFile(atPath: stagingURL.path, contents: nil)

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    let process = Process()
                    process.executableURL = executableURL
                    process.arguments = args
                    process.environment = ProcessEnvironmentBuilder.mergedGUIEnvironment()

                    let stdoutPipe = Pipe()
                    let stderrPipe = Pipe()
                    process.standardOutput = stdoutPipe
                    process.standardError = stderrPipe
                    process.standardInput = FileHandle.nullDevice

                    guard terminationBox.register(process) else {
                        try? FileManager.default.removeItem(at: stagingURL)
                        continuation.resume(throwing: ControlMasterError.cancelled)
                        return
                    }

                    let outputHandle: FileHandle
                    do {
                        outputHandle = try FileHandle(forWritingTo: stagingURL)
                    } catch {
                        try? FileManager.default.removeItem(at: stagingURL)
                        continuation.resume(throwing: ControlMasterError.ioFailed(detail: error.localizedDescription))
                        return
                    }

                    do {
                        try process.run()
                    } catch {
                        try? outputHandle.close()
                        try? FileManager.default.removeItem(at: stagingURL)
                        continuation.resume(throwing: ControlMasterError.spawnFailed(detail: error.localizedDescription))
                        return
                    }

                    let ioGroup = DispatchGroup()
                    let writeErrorBox = LockedErrorBox()

                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        defer {
                            try? outputHandle.close()
                            ioGroup.leave()
                        }
                        let readHandle = stdoutPipe.fileHandleForReading
                        var totalWritten: Int64 = 0
                        while true {
                            let chunk = readHandle.readData(ofLength: 65_536)
                            if chunk.isEmpty {
                                break
                            }
                            do {
                                try outputHandle.write(contentsOf: chunk)
                                totalWritten += Int64(chunk.count)
                                onBytesWritten?(totalWritten)
                            } catch {
                                writeErrorBox.set(error)
                                if process.isRunning {
                                    process.terminate()
                                }
                                break
                            }
                        }
                    }

                    let stderrAcc = DataAccumulator()
                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        stderrAcc.append(stderrPipe.fileHandleForReading.readDataToEndOfFile())
                        ioGroup.leave()
                    }

                    process.waitUntilExit()
                    terminationBox.clearEscalations()
                    if terminationBox.wasCancelled || Task.isCancelled {
                        _ = ioGroup.wait(timeout: .now() + 0.25)
                    } else {
                        ioGroup.wait()
                    }

                    if terminationBox.wasCancelled || Task.isCancelled {
                        try? FileManager.default.removeItem(at: stagingURL)
                        continuation.resume(throwing: ControlMasterError.cancelled)
                        return
                    }

                    if let capturedWriteError = writeErrorBox.value {
                        try? FileManager.default.removeItem(at: stagingURL)
                        continuation.resume(throwing: ControlMasterError.ioFailed(detail: capturedWriteError.localizedDescription))
                        return
                    }

                    if process.terminationStatus == 0 {
                        do {
                            if FileManager.default.fileExists(atPath: destinationURL.path) {
                                _ = try FileManager.default.replaceItemAt(destinationURL, withItemAt: stagingURL)
                            } else {
                                try FileManager.default.moveItem(at: stagingURL, to: destinationURL)
                            }
                            continuation.resume(returning: 0)
                        } catch {
                            try? FileManager.default.removeItem(at: stagingURL)
                            continuation.resume(throwing: ControlMasterError.ioFailed(detail: error.localizedDescription))
                        }
                    } else {
                        try? FileManager.default.removeItem(at: stagingURL)
                        let errText = String(data: stderrAcc.snapshot(), encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                        if errText.isEmpty {
                            continuation.resume(returning: process.terminationStatus)
                        } else {
                            continuation.resume(throwing: ControlMasterError.ioFailed(detail: errText))
                        }
                    }
                }
            }
        } onCancel: {
            terminationBox.cancelAll()
        }
    }

    public func streamStdin(
        controlPath: String,
        remoteCommand: String,
        sourceProcessExecutable: URL,
        sourceArguments: [String],
        onBytesRead: (@Sendable (Int64) -> Void)?
    ) async throws -> ControlMasterCommandResult {
        try ensureControlSocketReady(controlPath: controlPath)

        let sshArgs = argumentBuilder(controlPath, remoteCommand)
        let terminationBox = ProcessTerminationBox(sigkillGraceSeconds: sigkillGraceSeconds)
        let grace = sigkillGraceSeconds

        return try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { continuation in
                DispatchQueue.global(qos: .userInitiated).async {
                    let sourceProcess = Process()
                    sourceProcess.executableURL = sourceProcessExecutable
                    sourceProcess.arguments = sourceArguments
                    sourceProcess.environment = ProcessEnvironmentBuilder.mergedGUIEnvironment()
                    sourceProcess.standardInput = FileHandle.nullDevice

                    let sourceStdout = Pipe()
                    let sourceStderr = Pipe()
                    sourceProcess.standardOutput = sourceStdout
                    sourceProcess.standardError = sourceStderr

                    let sshProcess = Process()
                    sshProcess.executableURL = executableURL
                    sshProcess.arguments = sshArgs
                    sshProcess.environment = ProcessEnvironmentBuilder.mergedGUIEnvironment()

                    let sshStdin = Pipe()
                    let sshStdout = Pipe()
                    let sshStderr = Pipe()
                    sshProcess.standardInput = sshStdin
                    sshProcess.standardOutput = sshStdout
                    sshProcess.standardError = sshStderr

                    guard terminationBox.register(sourceProcess),
                          terminationBox.register(sshProcess) else {
                        continuation.resume(throwing: ControlMasterError.cancelled)
                        return
                    }

                    var sshStarted = false
                    do {
                        try sshProcess.run()
                        sshStarted = true
                        try sourceProcess.run()
                    } catch {
                        try? sshStdin.fileHandleForWriting.close()
                        if sshStarted {
                            let killItem = terminateProcessWithEscalation(sshProcess, graceSeconds: grace)
                            sshProcess.waitUntilExit()
                            killItem?.cancel()
                        }
                        if sourceProcess.isRunning {
                            let srcKill = terminateProcessWithEscalation(sourceProcess, graceSeconds: grace)
                            sourceProcess.waitUntilExit()
                            srcKill?.cancel()
                        }
                        terminationBox.clearEscalations()
                        continuation.resume(throwing: ControlMasterError.spawnFailed(detail: error.localizedDescription))
                        return
                    }

                    let ioGroup = DispatchGroup()
                    let stdoutAcc = DataAccumulator()
                    let stderrAcc = DataAccumulator()
                    let sourceErrAcc = DataAccumulator()

                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        defer {
                            try? sshStdin.fileHandleForWriting.close()
                            ioGroup.leave()
                        }
                        let reader = sourceStdout.fileHandleForReading
                        let writer = sshStdin.fileHandleForWriting
                        var totalForwarded: Int64 = 0
                        while true {
                            let chunk = reader.readData(ofLength: 65_536)
                            if chunk.isEmpty {
                                break
                            }
                            do {
                                try writer.write(contentsOf: chunk)
                                totalForwarded += Int64(chunk.count)
                                onBytesRead?(totalForwarded)
                            } catch {
                                if sourceProcess.isRunning {
                                    sourceProcess.terminate()
                                }
                                break
                            }
                        }
                    }

                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        stdoutAcc.append(sshStdout.fileHandleForReading.readDataToEndOfFile())
                        ioGroup.leave()
                    }

                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        stderrAcc.append(sshStderr.fileHandleForReading.readDataToEndOfFile())
                        ioGroup.leave()
                    }

                    ioGroup.enter()
                    DispatchQueue.global(qos: .userInitiated).async {
                        sourceErrAcc.append(sourceStderr.fileHandleForReading.readDataToEndOfFile())
                        ioGroup.leave()
                    }

                    sourceProcess.waitUntilExit()
                    sshProcess.waitUntilExit()
                    terminationBox.clearEscalations()
                    if terminationBox.wasCancelled || Task.isCancelled {
                        _ = ioGroup.wait(timeout: .now() + 0.25)
                    } else {
                        ioGroup.wait()
                    }

                    if terminationBox.wasCancelled || Task.isCancelled {
                        continuation.resume(throwing: ControlMasterError.cancelled)
                        return
                    }

                    if sourceProcess.terminationStatus != 0 && sshProcess.terminationStatus == 0 {
                        let sourceErr = String(data: sourceErrAcc.snapshot(), encoding: .utf8) ?? "source process failed"
                        continuation.resume(throwing: ControlMasterError.ioFailed(detail: sourceErr))
                        return
                    }

                    continuation.resume(
                        returning: ControlMasterCommandResult(
                            exitCode: sshProcess.terminationStatus,
                            stdout: stdoutAcc.snapshot(),
                            stderr: stderrAcc.snapshot()
                        )
                    )
                }
            }
        } onCancel: {
            terminationBox.cancelAll()
        }
    }

    private func ensureControlSocketReady(controlPath: String) throws {
        let trimmed = controlPath.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            throw ControlMasterError.controlSocketUnavailable
        }
        if validateControlSocketExists && !FileManager.default.fileExists(atPath: trimmed) {
            throw ControlMasterError.controlSocketUnavailable
        }
    }
}
