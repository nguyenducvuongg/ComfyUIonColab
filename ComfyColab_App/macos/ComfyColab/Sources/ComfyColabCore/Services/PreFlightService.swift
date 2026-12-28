import Darwin
import Foundation

enum CommandTimeoutError: Error, Equatable, Sendable {
    case timedOut(TimeInterval)
}

/// Snapshot of local macOS prerequisites required before launching a Colab session.
public struct PreFlightReport: Equatable, Sendable {
    public let colabBinaryURL: URL?
    public let hasSSHKey: Bool
    public let updateCheckDisabled: Bool
    public let uvBinaryURL: URL?

    public init(
        colabBinaryURL: URL?,
        hasSSHKey: Bool,
        updateCheckDisabled: Bool,
        uvBinaryURL: URL?
    ) {
        self.colabBinaryURL = colabBinaryURL
        self.hasSSHKey = hasSSHKey
        self.updateCheckDisabled = updateCheckDisabled
        self.uvBinaryURL = uvBinaryURL
    }

    /// True when `colab` is resolved, `~/.ssh/id_ed25519` pair exists, and background update checks are disabled.
    public var isReady: Bool {
        colabBinaryURL != nil && hasSSHKey && updateCheckDisabled
    }
}

/// Output captured from a synchronous pre-flight subprocess invocation.
public struct PreFlightCommandResult: Equatable, Sendable {
    public let exitCode: Int32
    public let stdout: String
    public let stderr: String

    public init(exitCode: Int32, stdout: String = "", stderr: String = "") {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }
}

/// Abstraction for executing pre-flight setup commands (`uv`, `ssh-keygen`) cleanly in tests.
public protocol PreFlightCommandRunning: Sendable {
    func run(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]?
    ) throws -> PreFlightCommandResult

    func run(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]?,
        timeoutSeconds: TimeInterval?
    ) throws -> PreFlightCommandResult
}

public extension PreFlightCommandRunning {
    func run(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]?,
        timeoutSeconds: TimeInterval?
    ) throws -> PreFlightCommandResult {
        try run(executableURL: executableURL, arguments: arguments, environment: environment)
    }
}

private final class LockedTimeoutState: @unchecked Sendable {
    private let lock = NSLock()
    private var _didTimeout = false
    private var _completed = false
    private var workItems: [DispatchWorkItem] = []

    var didTimeout: Bool {
        lock.lock()
        defer { lock.unlock() }
        return _didTimeout
    }

    func markTimedOut() -> Bool {
        lock.lock()
        defer { lock.unlock() }
        guard !_completed else { return false }
        _didTimeout = true
        return true
    }

    func appendWorkItem(_ item: DispatchWorkItem) {
        lock.lock()
        if _completed {
            lock.unlock()
            item.cancel()
            return
        }
        workItems.append(item)
        lock.unlock()
    }

    func cancelAll() {
        lock.lock()
        _completed = true
        let items = workItems
        workItems.removeAll()
        lock.unlock()
        for item in items {
            item.cancel()
        }
    }
}

private final class AsyncPipeReader: @unchecked Sendable {
    private let fileHandle: FileHandle
    private let lock = NSLock()
    private var data = Data()

    init(pipe: Pipe) {
        self.fileHandle = pipe.fileHandleForReading
    }

    func readToEnd() {
        let captured = fileHandle.readDataToEndOfFile()
        lock.lock()
        data = captured
        lock.unlock()
    }

    func snapshot() -> Data {
        lock.lock()
        defer { lock.unlock() }
        return data
    }
}

/// Default `Foundation.Process` runner for local setup commands.
/// Builds subprocess environments suitable for launching CLI tools (`colab`, `uv`, `ssh`) from a GUI app bundle.
public enum ProcessEnvironmentBuilder {
    /// Returns a merged subprocess environment with standard CLI paths (`~/.local/bin`, Homebrew) and UTF-8 Python defaults.
    public static func mergedGUIEnvironment(
        base: [String: String] = ProcessInfo.processInfo.environment,
        extra: [String: String]? = nil,
        homeDirectoryPath: String = NSHomeDirectory()
    ) -> [String: String] {
        var env = base

        let trimmedHome = homeDirectoryPath.hasSuffix("/") && homeDirectoryPath.count > 1
            ? String(homeDirectoryPath.dropLast())
            : homeDirectoryPath

        let requiredPaths = [
            "\(trimmedHome)/.local/bin",
            "/opt/homebrew/bin",
            "/opt/homebrew/sbin",
            "/usr/local/bin",
            "/usr/bin",
            "/bin",
            "/usr/sbin",
            "/sbin"
        ]

        let existingComponents = (env["PATH"] ?? "")
            .split(separator: ":")
            .map(String.init)
            .filter { !$0.isEmpty }

        var seen = Set<String>()
        var mergedPaths: [String] = []
        for entry in requiredPaths + existingComponents where seen.insert(entry).inserted {
            mergedPaths.append(entry)
        }
        env["PATH"] = mergedPaths.joined(separator: ":")

        let utf8Defaults: [(String, String)] = [
            ("PYTHONUTF8", "1"),
            ("PYTHONUNBUFFERED", "1"),
            ("LANG", "en_US.UTF-8"),
            ("LC_ALL", "en_US.UTF-8")
        ]
        for (key, defaultValue) in utf8Defaults {
            let current = env[key]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            if current.isEmpty {
                env[key] = defaultValue
            }
        }

        if let extra {
            for (key, value) in extra {
                env[key] = value
            }
        }

        return env
    }
}

public struct SystemPreFlightCommandRunner: PreFlightCommandRunning, Sendable {
    public let sigkillGraceSeconds: TimeInterval

    public init(sigkillGraceSeconds: TimeInterval = 1.5) {
        self.sigkillGraceSeconds = max(0.05, sigkillGraceSeconds)
    }

    public func run(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]?
    ) throws -> PreFlightCommandResult {
        try run(
            executableURL: executableURL,
            arguments: arguments,
            environment: environment,
            timeoutSeconds: nil
        )
    }

    public func run(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]?,
        timeoutSeconds: TimeInterval?
    ) throws -> PreFlightCommandResult {
        let process = Process()
        process.executableURL = executableURL
        process.arguments = arguments
        process.environment = ProcessEnvironmentBuilder.mergedGUIEnvironment(extra: environment)

        let stdoutPipe = Pipe()
        let stderrPipe = Pipe()
        process.standardOutput = stdoutPipe
        process.standardError = stderrPipe
        // Prevent interactive stdin prompts (e.g., ssh-keygen overwrite confirmation) from hanging.
        process.standardInput = FileHandle.nullDevice

        let stdoutReader = AsyncPipeReader(pipe: stdoutPipe)
        let stderrReader = AsyncPipeReader(pipe: stderrPipe)

        try process.run()

        let timeoutState = LockedTimeoutState()
        let grace = sigkillGraceSeconds
        if let timeoutSeconds, timeoutSeconds > 0 {
            let timeoutItem = DispatchWorkItem {
                guard timeoutState.markTimedOut() else { return }
                if process.isRunning {
                    process.terminate()
                }
                let pid = process.processIdentifier
                // Never signal -pid here because Foundation.Process shares the caller's process group.
                if pid > 0 && process.isRunning {
                    let killItem = DispatchWorkItem {
                        if process.isRunning {
                            _ = Darwin.kill(pid, SIGKILL)
                        }
                    }
                    timeoutState.appendWorkItem(killItem)
                    DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + grace, execute: killItem)
                }
            }
            timeoutState.appendWorkItem(timeoutItem)
            DispatchQueue.global(qos: .utility).asyncAfter(deadline: .now() + timeoutSeconds, execute: timeoutItem)
        }

        // Drain stdout and stderr concurrently to avoid pipe buffer deadlocks before waitUntilExit.
        let group = DispatchGroup()

        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            stdoutReader.readToEnd()
            group.leave()
        }

        group.enter()
        DispatchQueue.global(qos: .userInitiated).async {
            stderrReader.readToEnd()
            group.leave()
        }

        process.waitUntilExit()
        timeoutState.cancelAll()

        if let timeoutSeconds, timeoutSeconds > 0, timeoutState.didTimeout {
            _ = group.wait(timeout: .now() + 0.25)
            throw CommandTimeoutError.timedOut(timeoutSeconds)
        }

        group.wait()

        let stdout = String(data: stdoutReader.snapshot(), encoding: .utf8) ?? ""
        let stderr = String(data: stderrReader.snapshot(), encoding: .utf8) ?? ""
        return PreFlightCommandResult(exitCode: process.terminationStatus, stdout: stdout, stderr: stderr)
    }
}

/// Inspects and repairs macOS prerequisites: `colab` absolute binary path, Ed25519 SSH key, and `colab-cli` settings.
public final class PreFlightService: Sendable {
    public static let colabInstallArguments = ["tool", "install", "google-colab-cli"]

    public let homeDirectory: URL
    public let extraSearchDirectories: [URL]
    public let standardSearchDirectories: [URL]
    public let environmentPath: String?
    public let sshKeygenURL: URL
    private let commandRunner: any PreFlightCommandRunning

    public init(
        homeDirectory: URL = FileManager.default.homeDirectoryForCurrentUser,
        extraSearchDirectories: [URL] = [],
        standardSearchDirectories: [URL]? = nil,
        environmentPath: String? = ProcessInfo.processInfo.environment["PATH"],
        sshKeygenURL: URL = URL(fileURLWithPath: "/usr/bin/ssh-keygen"),
        commandRunner: any PreFlightCommandRunning = SystemPreFlightCommandRunner()
    ) {
        self.homeDirectory = homeDirectory
        self.extraSearchDirectories = extraSearchDirectories
        self.standardSearchDirectories = standardSearchDirectories ?? [
            URL(fileURLWithPath: "/opt/homebrew/bin", isDirectory: true),
            homeDirectory.appendingPathComponent(".local/bin", isDirectory: true),
            URL(fileURLWithPath: "/usr/local/bin", isDirectory: true)
        ]
        self.environmentPath = environmentPath
        self.sshKeygenURL = sshKeygenURL
        self.commandRunner = commandRunner
    }

    public var sshDirectoryURL: URL {
        homeDirectory.appendingPathComponent(".ssh", isDirectory: true)
    }

    public var privateKeyURL: URL {
        sshDirectoryURL.appendingPathComponent("id_ed25519", isDirectory: false)
    }

    public var publicKeyURL: URL {
        sshDirectoryURL.appendingPathComponent("id_ed25519.pub", isDirectory: false)
    }

    public var defaultSettingsURL: URL {
        homeDirectory
            .appendingPathComponent(".config", isDirectory: true)
            .appendingPathComponent("colab-cli", isDirectory: true)
            .appendingPathComponent("settings.json", isDirectory: false)
    }

    /// Evaluates current local readiness without mutating files or spawning installers.
    public func inspectEnvironment() -> PreFlightReport {
        let colabURL = resolveBinaryPath(named: "colab")
        let uvURL = resolveBinaryPath(named: "uv")
        let hasSSHKey = isNonEmptyRegularFile(at: privateKeyURL) && isNonEmptyRegularFile(at: publicKeyURL)
        let updateCheckDisabled = isUpdateCheckDisabled(at: defaultSettingsURL)

        return PreFlightReport(
            colabBinaryURL: colabURL,
            hasSSHKey: hasSSHKey,
            updateCheckDisabled: updateCheckDisabled,
            uvBinaryURL: uvURL
        )
    }

    /// Resolves an executable binary to an absolute `URL` using default search directories and configured `PATH`.
    public func resolveBinaryPath(named name: String) -> URL? {
        resolveBinaryPath(named: name, searchPaths: nil, envPath: environmentPath)
    }

    /// Resolves an executable binary to an absolute `URL` using explicit search directories and optional `PATH` string.
    public func resolveBinaryPath(named name: String, searchPaths: [URL]?, envPath: String?) -> URL? {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty else { return nil }

        if trimmedName.hasPrefix("/") {
            let directURL = URL(fileURLWithPath: trimmedName, isDirectory: false)
            return isExecutableRegularFile(at: directURL) ? directURL : nil
        }

        var candidateDirectories = searchPaths ?? (extraSearchDirectories + standardSearchDirectories)
        if let envPath, !envPath.isEmpty {
            for component in envPath.split(separator: ":") {
                let path = String(component).trimmingCharacters(in: .whitespacesAndNewlines)
                guard !path.isEmpty else { continue }
                candidateDirectories.append(URL(fileURLWithPath: path, isDirectory: true))
            }
        }

        var seenPaths = Set<String>()
        for directory in candidateDirectories {
            let normalizedPath = directory.standardizedFileURL.path
            guard seenPaths.insert(normalizedPath).inserted else { continue }

            let candidate = directory.appendingPathComponent(trimmedName, isDirectory: false)
            if isExecutableRegularFile(at: candidate) {
                return candidate
            }
        }

        return nil
    }

    /// Runs `uv tool install google-colab-cli` and returns the resolved absolute `colab` binary path.
    @discardableResult
    public func installColabCLI() async throws -> URL {
        guard let uvURL = resolveBinaryPath(named: "uv") else {
            throw AppError.unknown(detail: "uv is required to install google-colab-cli")
        }

        var childEnv = ProcessInfo.processInfo.environment
        childEnv["HOME"] = homeDirectory.path
        if let environmentPath {
            childEnv["PATH"] = environmentPath
        }

        let runner = commandRunner
        let envCopy = childEnv
        let result = try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<PreFlightCommandResult, Error>) in
            DispatchQueue.global(qos: .userInitiated).async {
                do {
                    let output = try runner.run(
                        executableURL: uvURL,
                        arguments: Self.colabInstallArguments,
                        environment: envCopy
                    )
                    continuation.resume(returning: output)
                } catch {
                    continuation.resume(throwing: error)
                }
            }
        }

        guard result.exitCode == 0 else {
            let detailText = [result.stderr, result.stdout]
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .first { !$0.isEmpty } ?? "exit code \(result.exitCode)"
            throw AppError.unknown(detail: "uv tool install google-colab-cli failed: \(detailText)")
        }

        guard let colabURL = resolveBinaryPath(named: "colab") else {
            throw AppError.cliMissing
        }
        return colabURL
    }

    /// Ensures `~/.ssh/id_ed25519` and `.pub` exist with `0700` directory and `0600` private key permissions.
    @discardableResult
    public func ensureEd25519Key() throws -> URL {
        let fm = FileManager.default
        let hasPrivate = isNonEmptyRegularFile(at: privateKeyURL)
        let hasPublic = isNonEmptyRegularFile(at: publicKeyURL)

        if hasPrivate && hasPublic {
            try enforceSSHPermissions(includePrivateKey: true)
            return privateKeyURL
        }

        if fm.fileExists(atPath: privateKeyURL.path) || fm.fileExists(atPath: publicKeyURL.path) {
            throw AppError.sshKeyGenerationFailed(
                detail: "Incomplete or unreadable Ed25519 keypair in \(sshDirectoryURL.path)"
            )
        }

        do {
            try fm.createDirectory(at: sshDirectoryURL, withIntermediateDirectories: true)
            try enforceSSHPermissions(includePrivateKey: false)

            let result = try commandRunner.run(
                executableURL: sshKeygenURL,
                arguments: ["-t", "ed25519", "-N", "", "-f", privateKeyURL.path],
                environment: nil
            )

            guard result.exitCode == 0 else {
                let detail = [result.stderr, result.stdout]
                    .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                    .first { !$0.isEmpty } ?? "ssh-keygen exited with \(result.exitCode)"
                throw AppError.sshKeyGenerationFailed(detail: detail)
            }

            guard isNonEmptyRegularFile(at: privateKeyURL), isNonEmptyRegularFile(at: publicKeyURL) else {
                throw AppError.sshKeyGenerationFailed(detail: "ssh-keygen succeeded but key files are missing")
            }

            try enforceSSHPermissions(includePrivateKey: true)
            return privateKeyURL
        } catch let appError as AppError {
            throw appError
        } catch {
            throw AppError.sshKeyGenerationFailed(detail: error.localizedDescription)
        }
    }

    /// Runs `ensureEd25519Key()` off the main actor so `ssh-keygen` never blocks UI responsiveness.
    @discardableResult
    public func ensureEd25519KeyAsync() async throws -> URL {
        try await Task.detached(priority: .userInitiated) { [self] in
            try self.ensureEd25519Key()
        }.value
    }

    /// Sets `"enable_update_check": false` in `colab-cli/settings.json` while preserving all existing keys.
    public func ensureSettingsDisableUpdateCheck(settingsURL: URL? = nil) throws {
        let fm = FileManager.default
        let targetURL = settingsURL ?? defaultSettingsURL
        let parentDir = targetURL.deletingLastPathComponent()

        try fm.createDirectory(at: parentDir, withIntermediateDirectories: true)

        var dictionary: [String: Any] = [:]
        if fm.fileExists(atPath: targetURL.path) {
            let existingData = try Data(contentsOf: targetURL)
            if !existingData.isEmpty {
                let parsed = try JSONSerialization.jsonObject(with: existingData, options: [])
                guard let existingDict = parsed as? [String: Any] else {
                    throw AppError.unknown(detail: "Expected JSON object in \(targetURL.path)")
                }
                dictionary = existingDict
            }
        }

        dictionary["enable_update_check"] = false
        var serialized = try JSONSerialization.data(withJSONObject: dictionary, options: [.prettyPrinted, .sortedKeys])
        serialized.append(0x0A)
        try serialized.write(to: targetURL, options: [.atomic])
    }

    private func isExecutableRegularFile(at url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDirectory)
        return exists && !isDirectory.boolValue && FileManager.default.isExecutableFile(atPath: url.path)
    }

    private func isNonEmptyRegularFile(at url: URL) -> Bool {
        var isDirectory: ObjCBool = false
        let fm = FileManager.default
        guard fm.fileExists(atPath: url.path, isDirectory: &isDirectory), !isDirectory.boolValue else {
            return false
        }
        let size = (try? fm.attributesOfItem(atPath: url.path)[.size] as? NSNumber)?.intValue ?? 0
        return size > 0
    }

    private func isUpdateCheckDisabled(at url: URL) -> Bool {
        guard FileManager.default.fileExists(atPath: url.path),
              let data = try? Data(contentsOf: url),
              let parsed = try? JSONSerialization.jsonObject(with: data, options: []),
              let dict = parsed as? [String: Any],
              let enabled = dict["enable_update_check"] as? Bool else {
            return false
        }
        return enabled == false
    }

    private func enforceSSHPermissions(includePrivateKey: Bool) throws {
        let fm = FileManager.default
        try fm.setAttributes([.posixPermissions: 0o700], ofItemAtPath: sshDirectoryURL.path)
        if includePrivateKey && fm.fileExists(atPath: privateKeyURL.path) {
            try fm.setAttributes([.posixPermissions: 0o600], ofItemAtPath: privateKeyURL.path)
        }
    }
}
