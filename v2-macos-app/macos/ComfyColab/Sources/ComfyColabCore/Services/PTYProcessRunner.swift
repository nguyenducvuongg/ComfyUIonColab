import Darwin
import Foundation

/// Errors thrown when launching or writing to a pseudo-terminal child process.
public enum PTYProcessError: Error, Equatable, LocalizedError, Sendable {
    case executableNotFound(String)
    case forkPTYFailed(errno: Int32)
    case pipeCreationFailed(errno: Int32)
    case inputStreamClosed
    case invalidUTF8Input
    case writeFailed(errno: Int32)

    public var errorDescription: String? {
        switch self {
        case .executableNotFound(let path):
            return "Executable not found or not executable: \(path)"
        case .forkPTYFailed(let code):
            return "forkpty failed with errno \(code): \(String(cString: strerror(code)))"
        case .pipeCreationFailed(let code):
            return "pipe creation failed with errno \(code): \(String(cString: strerror(code)))"
        case .inputStreamClosed:
            return "PTY input stream is already closed"
        case .invalidUTF8Input:
            return "Unable to encode PTY input as UTF-8"
        case .writeFailed(let code):
            return "Failed writing to PTY with errno \(code): \(String(cString: strerror(code)))"
        }
    }
}

/// Active pseudo-terminal process handle supporting interactive input, graceful termination, and reaping.
public protocol PTYHandleProtocol: Sendable {
    var processIdentifier: pid_t { get }
    func sendInput(_ input: String) throws
    @discardableResult
    func terminateGracefully(timeout: TimeInterval) async -> Int32
    func waitUntilExit() async -> Int32
}

public extension PTYHandleProtocol {
    @discardableResult
    func terminateGracefully() async -> Int32 {
        await terminateGracefully(timeout: 3.0)
    }
}

public typealias PTYProcessHandle = PTYHandleProtocol

/// Spawns interactive CLI commands (`colab new`, `colab drivemount`, `ssh`) inside a pseudo-terminal.
public protocol PTYRunning: Sendable {
    func spawn(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]?,
        onOutput: @escaping @Sendable (String) -> Void
    ) throws -> any PTYHandleProtocol
}

public extension PTYRunning {
    func spawn(
        executableURL: URL,
        arguments: [String],
        onOutput: @escaping @Sendable (String) -> Void
    ) throws -> any PTYHandleProtocol {
        try spawn(
            executableURL: executableURL,
            arguments: arguments,
            environment: nil,
            onOutput: onOutput
        )
    }
}

public typealias PTYProcessRunning = PTYRunning

private final class PTYSessionState: @unchecked Sendable {
    let pid: pid_t

    private let lock = NSLock()
    private var masterFD: Int32
    private var wakeReadFD: Int32
    private var wakeWriteFD: Int32
    private var isMasterClosed = false
    private var isReaderFinished = false
    private var reapedExitCode: Int32?
    private var exitContinuations: [CheckedContinuation<Int32, Never>] = []
    private let readerDrainSemaphore = DispatchSemaphore(value: 0)

    init(pid: pid_t, masterFD: Int32, wakeReadFD: Int32, wakeWriteFD: Int32) {
        self.pid = pid
        self.masterFD = masterFD
        self.wakeReadFD = wakeReadFD
        self.wakeWriteFD = wakeWriteFD
    }

    deinit {
        lock.lock()
        let mfd = masterFD
        let rfd = wakeReadFD
        let wfd = wakeWriteFD
        masterFD = -1
        wakeReadFD = -1
        wakeWriteFD = -1
        isMasterClosed = true
        lock.unlock()

        if mfd >= 0 { _ = Darwin.close(mfd) }
        if rfd >= 0 { _ = Darwin.close(rfd) }
        if wfd >= 0 { _ = Darwin.close(wfd) }
    }

    func sendInput(_ input: String) throws {
        guard let data = input.data(using: .utf8) else {
            throw PTYProcessError.invalidUTF8Input
        }
        guard !data.isEmpty else { return }

        try data.withUnsafeBytes { rawBuffer in
            guard let baseAddress = rawBuffer.baseAddress else { return }
            var totalWritten = 0
            let totalBytes = rawBuffer.count

            while totalWritten < totalBytes {
                var shouldPollFD: Int32 = -1
                var writeError: PTYProcessError?

                lock.lock()
                if isMasterClosed || masterFD < 0 || reapedExitCode != nil {
                    writeError = .inputStreamClosed
                } else {
                    let fd = masterFD
                    let ptr = baseAddress.advanced(by: totalWritten)
                    let written = Darwin.write(fd, ptr, totalBytes - totalWritten)
                    if written > 0 {
                        totalWritten += written
                    } else if written == -1 {
                        let code = errno
                        if code == EINTR {
                            // Retry on next iteration.
                        } else if code == EAGAIN || code == EWOULDBLOCK {
                            shouldPollFD = fd
                        } else if code == EIO || code == EPIPE || code == EBADF {
                            writeError = .inputStreamClosed
                        } else {
                            writeError = .writeFailed(errno: code)
                        }
                    } else {
                        writeError = .inputStreamClosed
                    }
                }
                lock.unlock()

                if let writeError {
                    throw writeError
                }

                if shouldPollFD >= 0 {
                    var pfd = pollfd(fd: shouldPollFD, events: Int16(POLLOUT), revents: 0)
                    _ = Darwin.poll(&pfd, 1, 50)
                }
            }
        }
    }

    func waitUntilExit() async -> Int32 {
        await withCheckedContinuation { continuation in
            lock.lock()
            if let code = reapedExitCode, isReaderFinished {
                lock.unlock()
                continuation.resume(returning: code)
                return
            }
            exitContinuations.append(continuation)
            lock.unlock()
        }
    }

    func terminateGracefully(timeout: TimeInterval) async -> Int32 {
        let alreadyExited: Bool = {
            lock.lock()
            defer { lock.unlock() }
            return reapedExitCode != nil
        }()
        if alreadyExited {
            return await waitUntilExit()
        }

        sendSignal(SIGTERM)

        let workItem = DispatchWorkItem { [weak self] in
            self?.sendSignal(SIGKILL)
        }
        let nanoseconds = Int(max(0, timeout) * 1_000_000_000)
        DispatchQueue.global(qos: .userInitiated).asyncAfter(
            deadline: .now() + .nanoseconds(nanoseconds),
            execute: workItem
        )

        let exitCode = await waitUntilExit()
        workItem.cancel()
        return exitCode
    }

    func shutdownFromDeinit() {
        lock.lock()
        let alreadyReaped = (reapedExitCode != nil)
        let wfd = wakeWriteFD
        wakeWriteFD = -1
        if !alreadyReaped {
            if Darwin.kill(-pid, SIGTERM) != 0 && errno == ESRCH {
                _ = Darwin.kill(pid, SIGTERM)
            }
        }
        lock.unlock()

        if wfd >= 0 {
            var byte: UInt8 = 1
            _ = Darwin.write(wfd, &byte, 1)
            _ = Darwin.close(wfd)
        }

        if !alreadyReaped {
            // Escalate abandoned live processes asynchronously so deinit never blocks the caller.
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + .milliseconds(250)) { [self] in
                self.sendSignal(SIGKILL)
            }
        }
    }

    func runReaderLoop(onOutput: @escaping @Sendable (String) -> Void) {
        lock.lock()
        let mfd = masterFD
        let rfd = wakeReadFD
        lock.unlock()

        var readBuffer = [UInt8](repeating: 0, count: 4096)
        var pendingUTF8 = Data()

        if mfd >= 0 && rfd >= 0 {
            outerLoop: while true {
                var fds = [
                    pollfd(fd: mfd, events: Int16(POLLIN), revents: 0),
                    pollfd(fd: rfd, events: Int16(POLLIN), revents: 0)
                ]

                let ready = Darwin.poll(&fds, 2, -1)
                if ready < 0 {
                    if errno == EINTR { continue }
                    break
                }

                let masterEvents = fds[0].revents
                let wakeEvents = fds[1].revents
                var sawEOF = false

                if (masterEvents & Int16(POLLIN | POLLHUP)) != 0 {
                    while true {
                        let bytesRead = Darwin.read(mfd, &readBuffer, readBuffer.count)
                        if bytesRead > 0 {
                            pendingUTF8.append(contentsOf: readBuffer[0..<bytesRead])
                            if let validText = Self.consumeValidUTF8Prefix(from: &pendingUTF8) {
                                onOutput(validText)
                            }
                        } else if bytesRead == 0 {
                            sawEOF = true
                            break
                        } else {
                            let code = errno
                            if code == EINTR { continue }
                            if code == EAGAIN || code == EWOULDBLOCK { break }
                            sawEOF = true
                            break
                        }
                    }
                }

                if sawEOF ||
                    (masterEvents & Int16(POLLHUP | POLLERR | POLLNVAL)) != 0 ||
                    (wakeEvents & Int16(POLLIN | POLLHUP | POLLERR | POLLNVAL)) != 0 {
                    break outerLoop
                }
            }
        }

        if !pendingUTF8.isEmpty {
            onOutput(String(decoding: pendingUTF8, as: UTF8.self))
            pendingUTF8.removeAll()
        }

        lock.lock()
        let closingMaster = masterFD
        let closingWakeRead = wakeReadFD
        masterFD = -1
        wakeReadFD = -1
        isMasterClosed = true
        isReaderFinished = true
        let exitCode = reapedExitCode
        let pendingContinuations: [CheckedContinuation<Int32, Never>]
        if exitCode != nil {
            pendingContinuations = exitContinuations
            exitContinuations.removeAll()
        } else {
            pendingContinuations = []
        }
        lock.unlock()

        if closingMaster >= 0 { _ = Darwin.close(closingMaster) }
        if closingWakeRead >= 0 { _ = Darwin.close(closingWakeRead) }

        readerDrainSemaphore.signal()

        if let exitCode {
            for continuation in pendingContinuations {
                continuation.resume(returning: exitCode)
            }
        }
    }

    func runReaperLoop() {
        var status: Int32 = 0
        while true {
            let result = Darwin.waitpid(pid, &status, 0)
            if result == -1 && errno == EINTR {
                continue
            }
            break
        }

        let exitCode = Self.decodeWaitStatus(status)

        lock.lock()
        reapedExitCode = exitCode
        let readerDone = isReaderFinished
        lock.unlock()

        if !readerDone {
            // Give the reader a short window to drain trailing PTY buffer before waking poll.
            if readerDrainSemaphore.wait(timeout: .now() + .milliseconds(100)) == .timedOut {
                signalReaderWakeup()
                readerDrainSemaphore.wait()
            }
        }

        lock.lock()
        let continuations = exitContinuations
        exitContinuations.removeAll()
        let wfd = wakeWriteFD
        wakeWriteFD = -1
        lock.unlock()

        if wfd >= 0 {
            _ = Darwin.close(wfd)
        }

        for continuation in continuations {
            continuation.resume(returning: exitCode)
        }
    }

    private func sendSignal(_ signal: Int32) {
        lock.lock()
        let alreadyReaped = (reapedExitCode != nil)
        if !alreadyReaped {
            if Darwin.kill(-pid, signal) != 0 && errno == ESRCH {
                _ = Darwin.kill(pid, signal)
            }
        }
        lock.unlock()
    }

    private func signalReaderWakeup() {
        lock.lock()
        let wfd = wakeWriteFD
        wakeWriteFD = -1
        lock.unlock()

        if wfd >= 0 {
            var byte: UInt8 = 1
            _ = Darwin.write(wfd, &byte, 1)
            _ = Darwin.close(wfd)
        }
    }

    private static func decodeWaitStatus(_ status: Int32) -> Int32 {
        let termStatus = status & 0x7f
        if termStatus == 0 {
            return (status >> 8) & 0xff
        }
        if termStatus != 0x7f {
            return 128 + termStatus
        }
        return -1
    }

    private static func consumeValidUTF8Prefix(from data: inout Data) -> String? {
        guard !data.isEmpty else { return nil }

        let count = data.count
        var holdBackBytes = 0
        let inspectLimit = min(count, 3)

        for offset in 1...inspectLimit {
            let idx = data.index(data.endIndex, offsetBy: -offset)
            let byte = data[idx]
            if byte < 0x80 {
                holdBackBytes = 0
                break
            }
            if (byte & 0xC0) != 0x80 {
                let expectedLength: Int
                if (byte & 0xE0) == 0xC0 {
                    expectedLength = 2
                } else if (byte & 0xF0) == 0xE0 {
                    expectedLength = 3
                } else if (byte & 0xF8) == 0xF0 {
                    expectedLength = 4
                } else {
                    expectedLength = 1
                }
                if offset < expectedLength {
                    holdBackBytes = offset
                }
                break
            }
        }

        let validCount = count - holdBackBytes
        guard validCount > 0 else { return nil }

        let prefix = data.prefix(validCount)
        let text = String(decoding: prefix, as: UTF8.self)
        data = holdBackBytes > 0 ? Data(data.suffix(holdBackBytes)) : Data()
        return text
    }
}

private final class DarwinPTYHandle: PTYHandleProtocol, @unchecked Sendable {
    private let session: PTYSessionState

    init(session: PTYSessionState) {
        self.session = session
    }

    deinit {
        session.shutdownFromDeinit()
    }

    var processIdentifier: pid_t {
        session.pid
    }

    func sendInput(_ input: String) throws {
        try session.sendInput(input)
    }

    @discardableResult
    func terminateGracefully(timeout: TimeInterval) async -> Int32 {
        await session.terminateGracefully(timeout: timeout)
    }

    func waitUntilExit() async -> Int32 {
        await session.waitUntilExit()
    }
}

/// Default `Darwin.forkpty` implementation of `PTYRunning` for interactive Colab CLI & SSH sessions.
public final class PTYProcessRunner: PTYRunning, Sendable {
    public init() {}

    public func spawn(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]? = nil,
        onOutput: @escaping @Sendable (String) -> Void
    ) throws -> any PTYHandleProtocol {
        let executablePath = executableURL.path
        var isDirectory: ObjCBool = false
        guard !executablePath.isEmpty,
              FileManager.default.fileExists(atPath: executablePath, isDirectory: &isDirectory),
              !isDirectory.boolValue,
              FileManager.default.isExecutableFile(atPath: executablePath) else {
            throw PTYProcessError.executableNotFound(executablePath)
        }

        var wakeFDs: [Int32] = [-1, -1]
        guard Darwin.pipe(&wakeFDs) == 0 else {
            throw PTYProcessError.pipeCreationFailed(errno: errno)
        }

        Self.configureNonBlockingCLOEXEC(wakeFDs[0])
        Self.configureNonBlockingCLOEXEC(wakeFDs[1])

        guard let cExec = strdup(executablePath) else {
            _ = Darwin.close(wakeFDs[0])
            _ = Darwin.close(wakeFDs[1])
            throw PTYProcessError.forkPTYFailed(errno: ENOMEM)
        }

        var cArgv: [UnsafeMutablePointer<CChar>?] = ([executablePath] + arguments).map { strdup($0) }
        cArgv.append(nil)

        let resolvedEnvironment = ProcessEnvironmentBuilder.mergedGUIEnvironment(extra: environment)
        var entries = resolvedEnvironment.map { strdup("\($0.key)=\($0.value)") }
        entries.append(nil)
        let cEnvp: [UnsafeMutablePointer<CChar>?]? = entries

        defer {
            free(cExec)
            for ptr in cArgv { free(ptr) }
            if let cEnvp {
                for ptr in cEnvp { free(ptr) }
            }
        }

        var masterFD: Int32 = -1
        var winSize = winsize(ws_row: 40, ws_col: 240, ws_xpixel: 0, ws_ypixel: 0)
        let childPID = Darwin.forkpty(&masterFD, nil, nil, &winSize)

        if childPID < 0 {
            let code = errno
            _ = Darwin.close(wakeFDs[0])
            _ = Darwin.close(wakeFDs[1])
            throw PTYProcessError.forkPTYFailed(errno: code)
        }

        if childPID == 0 {
            _ = Darwin.close(wakeFDs[0])
            _ = Darwin.close(wakeFDs[1])

            var emptyMask = sigset_t()
            Darwin.sigemptyset(&emptyMask)
            _ = Darwin.sigprocmask(SIG_SETMASK, &emptyMask, nil)

            Darwin.signal(SIGPIPE, SIG_DFL)
            Darwin.signal(SIGINT, SIG_DFL)
            Darwin.signal(SIGTERM, SIG_DFL)
            Darwin.signal(SIGHUP, SIG_DFL)
            Darwin.signal(SIGCHLD, SIG_DFL)

            if let cEnvp {
                cEnvp.withUnsafeBufferPointer { envBuffer in
                    cArgv.withUnsafeBufferPointer { argBuffer in
                        _ = Darwin.execve(cExec, argBuffer.baseAddress, envBuffer.baseAddress)
                    }
                }
            } else {
                cArgv.withUnsafeBufferPointer { argBuffer in
                    _ = Darwin.execv(cExec, argBuffer.baseAddress)
                }
            }
            Darwin._exit(127)
        }

        Self.configureNonBlockingCLOEXEC(masterFD)

        let session = PTYSessionState(
            pid: childPID,
            masterFD: masterFD,
            wakeReadFD: wakeFDs[0],
            wakeWriteFD: wakeFDs[1]
        )

        DispatchQueue.global(qos: .userInitiated).async {
            session.runReaderLoop(onOutput: onOutput)
        }
        DispatchQueue.global(qos: .utility).async {
            session.runReaperLoop()
        }

        return DarwinPTYHandle(session: session)
    }

    private static func configureNonBlockingCLOEXEC(_ fd: Int32) {
        _ = Darwin.fcntl(fd, F_SETFD, FD_CLOEXEC)
        let flags = Darwin.fcntl(fd, F_GETFL)
        if flags >= 0 {
            _ = Darwin.fcntl(fd, F_SETFL, flags | O_NONBLOCK)
        }
    }
}
