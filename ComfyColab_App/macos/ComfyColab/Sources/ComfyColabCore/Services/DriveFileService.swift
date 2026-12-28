import Combine
import Foundation

/// Interactive Google Drive Explorer service running lazy directory, preview, edit, upload, and download operations over `ControlMaster`.
@MainActor
public final class DriveFileService: ObservableObject {
    @Published public private(set) var isConnected: Bool = false
    @Published public private(set) var driveRootPath: String = AppSettings.defaultDriveDataPath
    @Published public private(set) var childrenByPath: [String: [DriveNode]] = [:]
    @Published public private(set) var diskStats: DriveDiskStats?
    @Published public private(set) var isLoadingDirectory: Bool = false
    @Published public private(set) var transferState: DriveTransferState = .idle
    @Published public private(set) var lastError: String?

    private let executor: any ControlMasterExecuting
    private var controlPath: String?
    private var activeTransferCancel: (@Sendable () -> Void)?
    private var activeTransferID: UUID?

    public init(executor: any ControlMasterExecuting = SystemControlMasterExecutor()) {
        self.executor = executor
    }

    public func bindConnection(controlPath: String, driveRootPath: String) {
        self.controlPath = controlPath
        self.driveRootPath = driveRootPath
        self.isConnected = !controlPath.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        self.lastError = nil
    }

    public func clearConnection() {
        cancelActiveTransfer()
        controlPath = nil
        isConnected = false
        isLoadingDirectory = false
        childrenByPath.removeAll()
        diskStats = nil
        transferState = .idle
        lastError = nil
    }

    /// Normalizes a relative Drive path, rejecting `..` or absolute traversals.
    public static func normalizeRelPath(_ rawPath: String) throws -> String {
        if rawPath.contains("\0") || rawPath.contains("\n") || rawPath.contains("\r") {
            throw DriveFileError.invalidPath(rawPath)
        }
        let cleaned = rawPath
            .replacingOccurrences(of: "\\", with: "/")
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if cleaned.isEmpty || cleaned == "." {
            return ""
        }
        let parts = cleaned.split(separator: "/").map(String.init).filter { !$0.isEmpty && $0 != "." }
        if parts.contains("..") {
            throw DriveFileError.invalidPath(rawPath)
        }
        return parts.joined(separator: "/")
    }

    @discardableResult
    public func listDirectory(
        relPath: String = "",
        search: String = "",
        forceRefresh: Bool = true
    ) async throws -> DriveListResponse {
        let normalized = try Self.normalizeRelPath(relPath)
        if !forceRefresh && search.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
           let cached = childrenByPath[normalized] {
            return DriveListResponse(path: normalized, parent: nil, entries: cached, disk: diskStats)
        }

        let activeControl = try requireControlPath()
        isLoadingDirectory = true
        lastError = nil
        defer { isLoadingDirectory = false }

        var args = ["--path", normalized]
        let trimmedSearch = search.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmedSearch.isEmpty {
            args.append(contentsOf: ["--search", trimmedSearch])
        }

        let cmd = SSHCommandBuilder.buildDriveFSCommand(
            driveDataPath: driveRootPath,
            subcommand: "list",
            arguments: args
        )
        let result = try await runCommand(controlPath: activeControl, remoteCommand: cmd, timeout: 25.0)
        guard let decoded = try? JSONDecoder().decode(DriveListResponse.self, from: result.stdout) else {
            throw DriveFileError.invalidPayload("drive-fs list")
        }

        if trimmedSearch.isEmpty {
            childrenByPath[normalized] = decoded.entries
        }
        if let disk = decoded.disk {
            diskStats = disk
        }
        return decoded
    }

    public func createFolder(parentRelPath: String, name: String) async throws {
        let trimmedName = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty,
              trimmedName != ".",
              trimmedName != "..",
              !trimmedName.contains("/"),
              !trimmedName.contains("\\") else {
            throw DriveFileError.invalidPath(name)
        }

        let normalizedParent = try Self.normalizeRelPath(parentRelPath)
        let targetRel = normalizedParent.isEmpty ? trimmedName : "\(normalizedParent)/\(trimmedName)"
        let activeControl = try requireControlPath()

        let cmd = SSHCommandBuilder.buildDriveFSCommand(
            driveDataPath: driveRootPath,
            subcommand: "mkdir",
            arguments: ["--path", targetRel]
        )
        _ = try await runCommand(controlPath: activeControl, remoteCommand: cmd, timeout: 20.0)
        _ = try await listDirectory(relPath: normalizedParent, forceRefresh: true)
    }

    @discardableResult
    public func createTextFile(
        in parentRelPath: String,
        filename: String,
        content: String = ""
    ) async throws -> String {
        let trimmedName = filename.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty,
              trimmedName != ".",
              trimmedName != "..",
              !trimmedName.contains("/"),
              !trimmedName.contains("\\") else {
            throw DriveFileError.invalidPath(filename)
        }

        let normalizedParent = try Self.normalizeRelPath(parentRelPath)
        let targetRel = normalizedParent.isEmpty ? trimmedName : "\(normalizedParent)/\(trimmedName)"
        try await saveTextFile(relPath: targetRel, content: content)
        return targetRel
    }

    @discardableResult
    public func deleteMultiple(_ items: [(relPath: String, isDir: Bool)]) async throws -> Int {
        guard !items.isEmpty else { return 0 }
        let activeControl = try requireControlPath()
        var deletedCount = 0
        var affectedParents: Set<String> = []

        for item in items {
            let normalized = try Self.normalizeRelPath(item.relPath)
            guard !normalized.isEmpty else {
                throw DriveFileError.protectedItem("/")
            }
            var args = ["--path", normalized]
            if item.isDir {
                args.append("--recursive")
            }
            let cmd = SSHCommandBuilder.buildDriveFSCommand(
                driveDataPath: driveRootPath,
                subcommand: "delete",
                arguments: args
            )
            _ = try await runCommand(controlPath: activeControl, remoteCommand: cmd, timeout: 30.0)
            deletedCount += 1
            invalidateCachedSubtree(relPath: normalized)
            let parent = normalized.split(separator: "/").dropLast().joined(separator: "/")
            affectedParents.insert(parent)
        }

        for parent in affectedParents.sorted() {
            _ = try? await listDirectory(relPath: parent, forceRefresh: true)
        }
        return deletedCount
    }

    public func rename(relPath: String, newName: String) async throws {
        let normalized = try Self.normalizeRelPath(relPath)
        let trimmedName = newName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedName.isEmpty,
              trimmedName != ".",
              trimmedName != "..",
              !trimmedName.contains("/"),
              !trimmedName.contains("\\") else {
            throw DriveFileError.invalidPath(newName)
        }

        let activeControl = try requireControlPath()
        let cmd = SSHCommandBuilder.buildDriveFSCommand(
            driveDataPath: driveRootPath,
            subcommand: "rename",
            arguments: ["--path", normalized, "--new-name", trimmedName]
        )
        _ = try await runCommand(controlPath: activeControl, remoteCommand: cmd, timeout: 20.0)

        let parent = normalized.split(separator: "/").dropLast().joined(separator: "/")
        invalidateCachedSubtree(relPath: normalized)
        _ = try await listDirectory(relPath: parent, forceRefresh: true)
    }

    public func move(relPath: String, destDirRelPath: String) async throws {
        let normalizedSrc = try Self.normalizeRelPath(relPath)
        let normalizedDest = try Self.normalizeRelPath(destDirRelPath)
        let activeControl = try requireControlPath()

        let cmd = SSHCommandBuilder.buildDriveFSCommand(
            driveDataPath: driveRootPath,
            subcommand: "move",
            arguments: ["--path", normalizedSrc, "--dest-dir", normalizedDest]
        )
        _ = try await runCommand(controlPath: activeControl, remoteCommand: cmd, timeout: 30.0)

        let oldParent = normalizedSrc.split(separator: "/").dropLast().joined(separator: "/")
        invalidateCachedSubtree(relPath: normalizedSrc)
        _ = try await listDirectory(relPath: oldParent, forceRefresh: true)
        if oldParent != normalizedDest {
            _ = try await listDirectory(relPath: normalizedDest, forceRefresh: true)
        }
    }

    public func delete(relPath: String, recursive: Bool) async throws {
        let normalized = try Self.normalizeRelPath(relPath)
        guard !normalized.isEmpty else {
            throw DriveFileError.protectedItem("/")
        }
        let activeControl = try requireControlPath()
        var args = ["--path", normalized]
        if recursive {
            args.append("--recursive")
        }
        let cmd = SSHCommandBuilder.buildDriveFSCommand(
            driveDataPath: driveRootPath,
            subcommand: "delete",
            arguments: args
        )
        _ = try await runCommand(controlPath: activeControl, remoteCommand: cmd, timeout: 30.0)

        let parent = normalized.split(separator: "/").dropLast().joined(separator: "/")
        invalidateCachedSubtree(relPath: normalized)
        _ = try await listDirectory(relPath: parent, forceRefresh: true)
    }

    private func invalidateCachedSubtree(relPath: String) {
        let normalized = relPath.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        childrenByPath.removeValue(forKey: normalized)
        guard !normalized.isEmpty else { return }
        let prefix = normalized + "/"
        for key in childrenByPath.keys where key.hasPrefix(prefix) {
            childrenByPath.removeValue(forKey: key)
        }
    }

    public func loadPreview(relPath: String) async throws -> DrivePreviewPayload {
        let normalized = try Self.normalizeRelPath(relPath)
        let activeControl = try requireControlPath()
        let cmd = SSHCommandBuilder.buildDriveFSCommand(
            driveDataPath: driveRootPath,
            subcommand: "preview",
            arguments: ["--path", normalized]
        )
        let result = try await runCommand(controlPath: activeControl, remoteCommand: cmd, timeout: 25.0)
        guard let payload = try? JSONDecoder().decode(DrivePreviewPayload.self, from: result.stdout) else {
            throw DriveFileError.invalidPayload("drive-fs preview")
        }
        return payload
    }

    public func saveTextFile(relPath: String, content: String) async throws {
        let normalized = try Self.normalizeRelPath(relPath)
        let activeControl = try requireControlPath()
        guard let data = content.data(using: .utf8) else {
            throw DriveFileError.invalidPayload("UTF-8 encoding failed")
        }
        let cmd = SSHCommandBuilder.buildDriveFSCommand(
            driveDataPath: driveRootPath,
            subcommand: "write-text",
            arguments: ["--path", normalized]
        )
        _ = try await runCommand(controlPath: activeControl, remoteCommand: cmd, stdinData: data, timeout: 25.0)

        let parent = normalized.split(separator: "/").dropLast().joined(separator: "/")
        _ = try? await listDirectory(relPath: parent, forceRefresh: true)
    }

    public func downloadFile(relPath: String, to destinationURL: URL) async throws {
        let normalized = try Self.normalizeRelPath(relPath)
        let activeControl = try requireControlPath()
        let filename = (normalized as NSString).lastPathComponent

        let cmd = SSHCommandBuilder.buildDriveFSCommand(
            driveDataPath: driveRootPath,
            subcommand: "read-raw",
            arguments: ["--path", normalized]
        )

        transferState = .downloading(name: filename, bytes: 0)
        let throttler = TransferProgressThrottler()
        let reportProgress: @Sendable (Int64) -> Void = { [weak self] totalBytes in
            guard let service = self, throttler.shouldEmit(bytes: totalBytes) else { return }
            Task { @MainActor in
                service.transferState = .downloading(name: filename, bytes: totalBytes)
            }
        }
        let task = Task { [executor, activeControl, cmd, destinationURL, reportProgress] in
            let code = try await executor.streamStdout(
                controlPath: activeControl,
                remoteCommand: cmd,
                destinationURL: destinationURL,
                onBytesWritten: reportProgress
            )
            guard code == 0 else {
                throw DriveFileError.commandFailed("Download exited with code \(code)")
            }
        }

        do {
            try await awaitTransferTask(task)
            transferState = .completed(message: filename)
        } catch is CancellationError {
            transferState = .failed(message: DriveFileError.cancelled.localizedDescription)
            throw DriveFileError.cancelled
        } catch let err as ControlMasterError where err == .cancelled {
            transferState = .failed(message: DriveFileError.cancelled.localizedDescription)
            throw DriveFileError.cancelled
        } catch {
            let msg = error.localizedDescription
            lastError = msg
            transferState = .failed(message: msg)
            throw error
        }
    }

    public func uploadLocalURLs(_ urls: [URL], to destDirRelPath: String) async throws {
        guard !urls.isEmpty else { return }
        let normalizedDest = try Self.normalizeRelPath(destDirRelPath)
        let activeControl = try requireControlPath()
        let tarExecutable = URL(fileURLWithPath: "/usr/bin/tar")

        // Group local URLs by parent directory to stream directly with `/usr/bin/tar -cf - -C <parent> <names>`
        var grouped: [URL: [String]] = [:]
        var parentOrder: [URL] = []
        for url in urls {
            let parent = url.deletingLastPathComponent()
            let name = url.lastPathComponent
            if grouped[parent] == nil {
                grouped[parent] = []
                parentOrder.append(parent)
            }
            grouped[parent]?.append(name)
        }

        let displayName = urls.count == 1 ? urls[0].lastPathComponent : "\(urls.count) items"
        let cmd = SSHCommandBuilder.buildDriveFSCommand(
            driveDataPath: driveRootPath,
            subcommand: "receive-tar",
            arguments: ["--dest", normalizedDest]
        )

        transferState = .uploading(name: displayName, bytes: 0)
        let throttler = TransferProgressThrottler()
        let makeUploadProgressHandler: (Int64) -> (@Sendable (Int64) -> Void) = { [weak self] baseOffset in
            { [weak self] batchBytes in
                guard let service = self else { return }
                let total = baseOffset + batchBytes
                guard throttler.shouldEmit(bytes: total) else { return }
                Task { @MainActor in
                    service.transferState = .uploading(name: displayName, bytes: total)
                }
            }
        }
        let task = Task { [executor, activeControl, cmd, parentOrder, grouped, tarExecutable] in
            var accumulatedBytes: Int64 = 0
            for parent in parentOrder {
                try Task.checkCancellation()
                let names = grouped[parent] ?? []
                guard !names.isEmpty else { continue }
                let args = ["-cf", "-", "-C", parent.path] + names
                let progressHandler = makeUploadProgressHandler(accumulatedBytes)
                let result = try await executor.streamStdin(
                    controlPath: activeControl,
                    remoteCommand: cmd,
                    sourceProcessExecutable: tarExecutable,
                    sourceArguments: args,
                    onBytesRead: progressHandler
                )
                if result.exitCode != 0 {
                    throw DriveFileError.commandFailed(Self.extractErrorMessage(from: result))
                }
                if let jsonObj = try? JSONSerialization.jsonObject(with: result.stdout) as? [String: Any],
                   let batchTotal = jsonObj["total_bytes"] as? NSNumber {
                    accumulatedBytes += batchTotal.int64Value
                }
            }
        }

        do {
            try await awaitTransferTask(task)
            transferState = .completed(message: displayName)
            _ = try? await listDirectory(relPath: normalizedDest, forceRefresh: true)
        } catch is CancellationError {
            transferState = .failed(message: DriveFileError.cancelled.localizedDescription)
            throw DriveFileError.cancelled
        } catch let err as ControlMasterError where err == .cancelled {
            transferState = .failed(message: DriveFileError.cancelled.localizedDescription)
            throw DriveFileError.cancelled
        } catch {
            let msg = error.localizedDescription
            lastError = msg
            transferState = .failed(message: msg)
            throw error
        }
    }

    public func cancelActiveTransfer() {
        activeTransferCancel?()
        activeTransferCancel = nil
        activeTransferID = nil
    }

    private func awaitTransferTask(_ task: Task<Void, Error>) async throws {
        cancelActiveTransfer()
        let transferID = UUID()
        activeTransferID = transferID
        activeTransferCancel = { task.cancel() }
        defer {
            if activeTransferID == transferID {
                activeTransferID = nil
                activeTransferCancel = nil
            }
        }
        try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
        }
    }

    private func requireControlPath() throws -> String {
        guard isConnected,
              let path = controlPath?.trimmingCharacters(in: .whitespacesAndNewlines),
              !path.isEmpty else {
            throw DriveFileError.notConnected
        }
        return path
    }

    private func runCommand(
        controlPath: String,
        remoteCommand: String,
        stdinData: Data? = nil,
        timeout: TimeInterval
    ) async throws -> ControlMasterCommandResult {
        do {
            let result = try await executor.run(
                controlPath: controlPath,
                remoteCommand: remoteCommand,
                stdinData: stdinData,
                timeoutSeconds: timeout
            )
            guard result.exitCode == 0 else {
                let errMsg = Self.extractErrorMessage(from: result)
                lastError = errMsg
                throw DriveFileError.commandFailed(errMsg)
            }
            return result
        } catch let cmErr as ControlMasterError {
            switch cmErr {
            case .controlSocketUnavailable:
                throw DriveFileError.notConnected
            case .cancelled:
                throw DriveFileError.cancelled
            default:
                throw DriveFileError.commandFailed(cmErr.localizedDescription)
            }
        }
    }

    private static func extractErrorMessage(from result: ControlMasterCommandResult) -> String {
        if let dict = try? JSONSerialization.jsonObject(with: result.stderr) as? [String: Any],
           let errText = dict["error"] as? String,
           !errText.isEmpty {
            return errText
        }
        let stderrTrimmed = result.stderrString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !stderrTrimmed.isEmpty {
            return stderrTrimmed
        }
        let stdoutTrimmed = result.stdoutString.trimmingCharacters(in: .whitespacesAndNewlines)
        if !stdoutTrimmed.isEmpty {
            return stdoutTrimmed
        }
        return "Drive command failed with exit code \(result.exitCode)"
    }
}

private final class TransferProgressThrottler: @unchecked Sendable {
    private let lock = NSLock()
    private let minInterval: CFAbsoluteTime
    private var lastEmitTime: CFAbsoluteTime = 0

    init(minInterval: TimeInterval = 0.1) {
        self.minInterval = minInterval
    }

    func shouldEmit(bytes: Int64) -> Bool {
        lock.withLock {
            let now = CFAbsoluteTimeGetCurrent()
            if bytes == 0 || lastEmitTime == 0 || (now - lastEmitTime) >= minInterval {
                lastEmitTime = now
                return true
            }
            return false
        }
    }
}
