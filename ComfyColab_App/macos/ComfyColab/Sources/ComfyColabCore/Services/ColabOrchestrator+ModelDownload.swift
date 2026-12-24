import Foundation

extension ColabOrchestrator {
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
}
