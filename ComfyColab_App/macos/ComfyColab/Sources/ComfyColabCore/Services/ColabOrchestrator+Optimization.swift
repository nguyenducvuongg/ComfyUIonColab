import Foundation

extension ColabOrchestrator {
    /// Refreshes remote Drive & NVMe disk space and reclaimable junk statistics over the existing ControlMaster socket.
    public func refreshStorageHealth() async {
        guard case .ready = state,
              let controlPath = activeControlPath,
              !controlPath.isEmpty,
              activeTunnelHandle != nil else {
            return
        }
        if controlMasterExecutor is SystemControlMasterExecutor,
           !FileManager.default.fileExists(atPath: controlPath) {
            return
        }

        let cmd = SSHCommandBuilder.buildDoctorStorageCommand(driveDataPath: settings.driveDataPath)
        do {
            let result = try await controlMasterExecutor.run(
                controlPath: controlPath,
                remoteCommand: cmd,
                stdinData: nil,
                timeoutSeconds: 20.0
            )
            guard result.exitCode == 0 else { return }
            if let snapshot = Self.decodeStorageHealth(from: result.stdout) {
                storageHealth = snapshot
            }
        } catch {
            // Non-fatal telemetry enhancement; keep session operational.
        }
    }

    /// Runs `comfycolab cleanup` (dry-run preview or actual cleanup) via the active ControlMaster socket.
    @discardableResult
    public func runStorageCleanup(dryRun: Bool) async throws -> StorageCleanupResult {
        guard case .ready = state else {
            throw ModelDownloadError.sessionNotReady
        }
        guard let controlPath = activeControlPath,
              !controlPath.isEmpty,
              activeTunnelHandle != nil else {
            throw ModelDownloadError.controlSocketUnavailable
        }
        if controlMasterExecutor is SystemControlMasterExecutor,
           !FileManager.default.fileExists(atPath: controlPath) {
            throw ModelDownloadError.controlSocketUnavailable
        }

        isCleaningStorage = true
        defer { isCleaningStorage = false }

        let cmd = SSHCommandBuilder.buildCleanupCommand(
            driveDataPath: settings.driveDataPath,
            dryRun: dryRun
        )
        let result = try await controlMasterExecutor.run(
            controlPath: controlPath,
            remoteCommand: cmd,
            stdinData: nil,
            timeoutSeconds: 45.0
        )
        guard result.exitCode == 0 else {
            let detail = result.stderrString.trimmingCharacters(in: .whitespacesAndNewlines)
            throw ModelDownloadError.commandFailed(
                exitCode: result.exitCode,
                detail: detail.isEmpty ? "cleanup failed" : detail
            )
        }

        guard let parsed = try? JSONDecoder().decode(StorageCleanupResult.self, from: result.stdout) else {
            throw ModelDownloadError.commandFailed(exitCode: -1, detail: "Invalid cleanup JSON payload")
        }

        lastStorageCleanup = parsed
        if !dryRun {
            appendLog("[StorageCleanup] Removed \(parsed.removedCount) item(s), freed \(parsed.freedBytes) bytes.")
            await refreshStorageHealth()
        }
        return parsed
    }

    /// Applies a recommended 1-click optimization action to `AppSettings` (note: GPU switch is handled by UI config binding).
    public func applyOptimizationAction(_ action: OptimizationQuickAction, persist: (AppSettings) -> Void) {
        switch action {
        case .applyBootProfile(let profile):
            persist(profile.applying(to: settings))
        case .applyVRAMPreset(let preset):
            var updated = settings
            updated.vramPreset = preset
            persist(updated)
        case .enableIdleWatchdog(let minutes):
            var updated = settings
            updated.idleStopMinutes = minutes
            persist(updated)
        case .switchGPUType, .runStorageCleanup:
            break
        }
    }

    nonisolated static func decodeStorageHealth(from data: Data) -> StorageHealthSnapshot? {
        guard let object = try? JSONSerialization.jsonObject(with: data, options: []),
              let dict = object as? [String: Any] else {
            return nil
        }
        let storageDict = (dict["storage"] as? [String: Any]) ?? dict
        guard storageDict["drive_free_bytes"] != nil || storageDict["nvme_free_bytes"] != nil,
              let normalizedData = try? JSONSerialization.data(withJSONObject: storageDict, options: []) else {
            return nil
        }
        return try? JSONDecoder().decode(StorageHealthSnapshot.self, from: normalizedData)
    }
}
