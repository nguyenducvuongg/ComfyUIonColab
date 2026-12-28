import Foundation

extension ColabOrchestrator {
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

    /// Stops any orphaned/hung Colab sessions and immediately retries provisioning with the given GPU/mode.
    public func cleanupOrphanedSessionsAndRetry(gpu config: GPUConfig, mode: SessionMode? = nil) async {
        await stopAllSessions()
        guard case .idle = state else {
            return
        }
        await startSession(gpu: config, mode: mode)
    }

    func stopActiveRuntimeForRestart() async {
        if let existingStopTask = activeStopTask {
            await existingStopTask.value
            return
        }

        authReturnState = nil
        await beginCoalescedStop()
    }

    func beginCoalescedStop() async {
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

    func teardownLocalHandles() async {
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
        activeTelemetryLocalPort = nil
        activeLocalURL = nil
        tailscaleURL = nil
        telemetry = nil
        storageHealth = nil
        lastStorageCleanup = nil
        resetTrainingGuardState()
        bootStageProfiler.reset()
        bootStageTimings = []
        lastTotalBootSeconds = nil
        existingSessions.removeAll { $0.id == sessionToStop }
        state = .idle
        appendLog("[ColabOrchestrator] Session stopped cleanly.")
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
            activeTelemetryLocalPort = nil
            activeLocalURL = nil
            tailscaleURL = nil
            telemetry = nil
            storageHealth = nil
            lastStorageCleanup = nil
            resetTrainingGuardState()
            bootStageProfiler.reset()
            bootStageTimings = []
            lastTotalBootSeconds = nil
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
            lastStopVerification = .unverified(
                detail: teardownErrorDetail ?? teardownError.localizedMessage(language: settings.language),
                verifiedAt: now
            )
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
}
