import Foundation

extension ColabOrchestrator {
    /// Refreshes Google Colab CLI authentication status via Keychain metadata and `colab whoami`.
    public func refreshAuthStatus() async {
        refreshPreFlight()
        guard let colabURL = resolvedColabBinaryURL else {
            authStatus = .signedOut
            computeUsage = nil
            return
        }
        authStatus = .checking
        let (resolvedStatus, preloadedUsage) = await authService.checkAuthStatusWithUsage(colabBinaryURL: colabURL)
        authStatus = resolvedStatus

        switch resolvedStatus {
        case .signedIn(let email, let provider, _, _):
            await finalizeSignedInStatus(email: email, provider: provider, colabURL: colabURL, preloadedUsage: preloadedUsage)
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

        let previousEmail = authStatus.email
        if let currentEmail = previousEmail {
            do {
                try await accountVault.saveActiveToken(forEmail: currentEmail, colabBinaryURL: colabURL)
                try accountVault.stashActiveSessionsFile(forEmail: currentEmail)
            } catch {
                appendLog("[ColabOrchestrator] Warning saving current account '\(currentEmail)' before swap: \(error.localizedDescription)")
            }
        }

        var tokenRestored = false
        do {
            try await accountVault.restoreToken(forEmail: account.email, colabBinaryURL: colabURL)
            tokenRestored = true
            try accountVault.restoreSessionsFile(forEmail: account.email)
        } catch {
            if tokenRestored, let previousEmail {
                try? await accountVault.restoreToken(forEmail: previousEmail, colabBinaryURL: colabURL)
            }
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

    private func finalizeSignedInStatus(
        email: String,
        provider: String,
        colabURL: URL,
        preloadedUsage: ColabComputeUsage? = nil
    ) async {
        computeUsage = preloadedUsage
        do {
            try await accountVault.saveActiveToken(forEmail: email, colabBinaryURL: colabURL)
        } catch {
            appendLog("[ColabOrchestrator] Could not save token snapshot for '\(email)': \(error.localizedDescription)")
        }
        upsertSavedAccount(email: email, provider: provider, usage: preloadedUsage)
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

    func upsertSavedAccount(email: String, provider: String, usage: ColabComputeUsage?) {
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
}
