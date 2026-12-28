import CryptoKit
import Foundation

/// Non-secret metadata persisted locally for each Google Colab account saved in macOS Keychain.
public struct SavedColabAccount: Identifiable, Equatable, Hashable, Codable, Sendable {
    public let email: String
    public let provider: String
    public let lastUsedAt: Date
    public let lastBalance: Double?
    public let lastUsageRatePerHour: Double?
    public let lastActiveAssignments: Int?

    public var id: String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    public init(
        email: String,
        provider: String = "oauth2",
        lastUsedAt: Date = Date(),
        lastBalance: Double? = nil,
        lastUsageRatePerHour: Double? = nil,
        lastActiveAssignments: Int? = nil
    ) {
        self.email = email
        self.provider = provider
        self.lastUsedAt = lastUsedAt
        self.lastBalance = lastBalance
        self.lastUsageRatePerHour = lastUsageRatePerHour
        self.lastActiveAssignments = lastActiveAssignments
    }
}

/// Persists non-secret saved account metadata (`email`, last Compute Units, timestamps).
public protocol SavedAccountStoring: Sendable {
    func loadAccounts() -> [SavedColabAccount]
    func saveAccounts(_ accounts: [SavedColabAccount])
}

public struct UserDefaultsSavedAccountStore: SavedAccountStoring, Sendable {
    public static let defaultStorageKey = "com.comfycolab.savedAccounts.v1"

    private let suiteName: String?
    private let storageKey: String

    public init(suiteName: String? = nil, storageKey: String = UserDefaultsSavedAccountStore.defaultStorageKey) {
        self.suiteName = suiteName
        self.storageKey = storageKey
    }

    public func loadAccounts() -> [SavedColabAccount] {
        let defaults = resolvedDefaults()
        guard let data = defaults.data(forKey: storageKey),
              let decoded = try? JSONDecoder().decode([SavedColabAccount].self, from: data) else {
            return []
        }
        return decoded.sorted { $0.lastUsedAt > $1.lastUsedAt }
    }

    public func saveAccounts(_ accounts: [SavedColabAccount]) {
        let defaults = resolvedDefaults()
        let sorted = accounts.sorted { $0.lastUsedAt > $1.lastUsedAt }
        if let data = try? JSONEncoder().encode(sorted) {
            defaults.set(data, forKey: storageKey)
        }
    }

    private func resolvedDefaults() -> UserDefaults {
        suiteName.flatMap { UserDefaults(suiteName: $0) } ?? .standard
    }
}

/// Errors thrown while saving, restoring, or deleting per-account Keychain tokens and session files.
public enum ColabAccountVaultError: Error, Equatable, Sendable, LocalizedError {
    case missingActiveToken
    case missingSavedToken(email: String)
    case keychainOperationFailed(String)
    case sessionFileError(String)

    public var errorDescription: String? {
        switch self {
        case .missingActiveToken:
            return "No active Google Colab OAuth token is currently stored in macOS Keychain."
        case .missingSavedToken(let email):
            return "No saved OAuth token found in vault for \(email)."
        case .keychainOperationFailed(let detail):
            return "Keychain vault operation failed: \(detail)"
        case .sessionFileError(let detail):
            return "Could not isolate sessions.json for account: \(detail)"
        }
    }
}

/// Manages per-account OAuth token snapshots in macOS Keychain and per-account `sessions.json` isolation.
public protocol ColabAccountVaulting: Sendable {
    func saveActiveToken(forEmail email: String, colabBinaryURL: URL) async throws
    func restoreToken(forEmail email: String, colabBinaryURL: URL) async throws
    func deleteToken(forEmail email: String, colabBinaryURL: URL) async throws
    func hasStoredToken(forEmail email: String, colabBinaryURL: URL) async -> Bool

    func stashActiveSessionsFile(forEmail email: String) throws
    func restoreSessionsFile(forEmail email: String) throws
    func clearActiveSessionsFile() throws
    func removeStashedSessionsFile(forEmail email: String)
}

public struct KeychainColabAccountVault: ColabAccountVaulting, Sendable {
    private let commandRunner: any PreFlightCommandRunning
    private let activeSessionsURL: URL
    private let legacyTokenURL: URL
    private let stashedSessionsDirectoryURL: URL
    private let timeoutSeconds: TimeInterval

    public init(
        commandRunner: any PreFlightCommandRunning = SystemPreFlightCommandRunner(),
        activeSessionsURL: URL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/colab-cli/sessions.json"),
        legacyTokenURL: URL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/colab-cli/token.json"),
        stashedSessionsDirectoryURL: URL = KeychainColabAccountVault.defaultStashDirectory(),
        timeoutSeconds: TimeInterval = 12.0
    ) {
        self.commandRunner = commandRunner
        self.activeSessionsURL = activeSessionsURL
        self.legacyTokenURL = legacyTokenURL
        self.stashedSessionsDirectoryURL = stashedSessionsDirectoryURL
        self.timeoutSeconds = max(0.2, timeoutSeconds)
    }

    public static func defaultStashDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Application Support", isDirectory: true)
        return base
            .appendingPathComponent("ComfyColab", isDirectory: true)
            .appendingPathComponent("account-sessions", isDirectory: true)
    }

    /// Reads line 1 shebang of `colab` CLI so Keychain calls share the exact same signed Python executable.
    public static func resolvePythonExecutable(fromColabURL colabURL: URL) -> URL {
        let shellNames: Set<String> = ["sh", "bash", "zsh", "dash", "ksh", "env"]
        if let handle = try? FileHandle(forReadingFrom: colabURL),
           let chunk = try? handle.read(upToCount: 512) {
            try? handle.close()
            if let text = String(data: chunk, encoding: .utf8),
               let firstLine = text.split(whereSeparator: \.isNewline).first {
                let line = String(firstLine).trimmingCharacters(in: .whitespacesAndNewlines)
                if line.hasPrefix("#!") {
                    let rawShebang = String(line.dropFirst(2)).trimmingCharacters(in: .whitespacesAndNewlines)
                    if !rawShebang.isEmpty,
                       URL(fileURLWithPath: rawShebang).lastPathComponent.lowercased().contains("python"),
                       FileManager.default.isExecutableFile(atPath: rawShebang) {
                        return URL(fileURLWithPath: rawShebang)
                    }
                    let parts = rawShebang.split(whereSeparator: \.isWhitespace).map(String.init)
                    if let firstToken = parts.first,
                       !firstToken.isEmpty {
                        let toolName = URL(fileURLWithPath: firstToken).lastPathComponent.lowercased()
                        if !shellNames.contains(toolName),
                           toolName.contains("python"),
                           FileManager.default.isExecutableFile(atPath: firstToken) {
                            return URL(fileURLWithPath: firstToken)
                        }
                    }
                }
            }
        }
        return URL(fileURLWithPath: "/usr/bin/env")
    }

    public func saveActiveToken(forEmail email: String, colabBinaryURL: URL) async throws {
        let normalized = normalizeEmail(email)
        guard !normalized.isEmpty else {
            throw ColabAccountVaultError.missingActiveToken
        }
        let result = try await runKeychainAction("save", accountKey: normalized, colabBinaryURL: colabBinaryURL)
        switch result.exitCode {
        case 0:
            return
        case 2:
            throw ColabAccountVaultError.missingActiveToken
        default:
            let detail = PTYOutputParser.stripANSI(result.stderr + "\n" + result.stdout)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            throw ColabAccountVaultError.keychainOperationFailed(
                detail.isEmpty ? "exit code \(result.exitCode)" : detail
            )
        }
    }

    public func restoreToken(forEmail email: String, colabBinaryURL: URL) async throws {
        let normalized = normalizeEmail(email)
        guard !normalized.isEmpty else {
            throw ColabAccountVaultError.missingSavedToken(email: email)
        }
        let result = try await runKeychainAction("restore", accountKey: normalized, colabBinaryURL: colabBinaryURL)
        switch result.exitCode {
        case 0:
            return
        case 3:
            throw ColabAccountVaultError.missingSavedToken(email: email)
        default:
            let detail = PTYOutputParser.stripANSI(result.stderr + "\n" + result.stdout)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            throw ColabAccountVaultError.keychainOperationFailed(
                detail.isEmpty ? "exit code \(result.exitCode)" : detail
            )
        }
    }

    public func deleteToken(forEmail email: String, colabBinaryURL: URL) async throws {
        let normalized = normalizeEmail(email)
        guard !normalized.isEmpty else { return }
        let result = try await runKeychainAction("delete", accountKey: normalized, colabBinaryURL: colabBinaryURL)
        guard result.exitCode == 0 else {
            let detail = PTYOutputParser.stripANSI(result.stderr + "\n" + result.stdout)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            throw ColabAccountVaultError.keychainOperationFailed(
                detail.isEmpty ? "exit code \(result.exitCode)" : detail
            )
        }
    }

    public func hasStoredToken(forEmail email: String, colabBinaryURL: URL) async -> Bool {
        let normalized = normalizeEmail(email)
        guard !normalized.isEmpty else { return false }
        do {
            let result = try await runKeychainAction("exists", accountKey: normalized, colabBinaryURL: colabBinaryURL)
            return result.exitCode == 0
        } catch {
            return false
        }
    }

    public func stashActiveSessionsFile(forEmail email: String) throws {
        let stashURL = stashedSessionsURL(forEmail: email)
        let fm = FileManager.default
        do {
            try fm.createDirectory(
                at: stashedSessionsDirectoryURL,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            if fm.fileExists(atPath: activeSessionsURL.path) {
                let data = try Data(contentsOf: activeSessionsURL)
                try writePrivateData(data, to: stashURL)
            } else if fm.fileExists(atPath: stashURL.path) {
                try fm.removeItem(at: stashURL)
            }
        } catch {
            throw ColabAccountVaultError.sessionFileError(error.localizedDescription)
        }
    }

    public func restoreSessionsFile(forEmail email: String) throws {
        let stashURL = stashedSessionsURL(forEmail: email)
        let fm = FileManager.default
        do {
            let activeParent = activeSessionsURL.deletingLastPathComponent()
            try fm.createDirectory(
                at: activeParent,
                withIntermediateDirectories: true,
                attributes: [.posixPermissions: 0o700]
            )
            if fm.fileExists(atPath: stashURL.path) {
                let data = try Data(contentsOf: stashURL)
                try writePrivateData(data, to: activeSessionsURL)
            } else if fm.fileExists(atPath: activeSessionsURL.path) {
                try fm.removeItem(at: activeSessionsURL)
            }
        } catch {
            throw ColabAccountVaultError.sessionFileError(error.localizedDescription)
        }
    }

    public func clearActiveSessionsFile() throws {
        let fm = FileManager.default
        guard fm.fileExists(atPath: activeSessionsURL.path) else { return }
        do {
            try fm.removeItem(at: activeSessionsURL)
        } catch {
            throw ColabAccountVaultError.sessionFileError(error.localizedDescription)
        }
    }

    public func removeStashedSessionsFile(forEmail email: String) {
        let stashURL = stashedSessionsURL(forEmail: email)
        try? FileManager.default.removeItem(at: stashURL)
    }

    /// Deterministic owner-only file path inside `stashedSessionsDirectoryURL` keyed by email SHA-256 hex.
    public func stashedSessionsURL(forEmail email: String) -> URL {
        let normalized = normalizeEmail(email)
        let digest = SHA256.hash(data: Data(normalized.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined()
        return stashedSessionsDirectoryURL.appendingPathComponent("\(hex).json", isDirectory: false)
    }

    private func writePrivateData(_ data: Data, to destination: URL) throws {
        try data.write(to: destination, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: destination.path)
    }

    private func normalizeEmail(_ email: String) -> String {
        email.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
    }

    private func runKeychainAction(
        _ action: String,
        accountKey: String,
        colabBinaryURL: URL
    ) async throws -> PreFlightCommandResult {
        let executable = Self.resolvePythonExecutable(fromColabURL: colabBinaryURL)
        var arguments: [String] = []
        if executable.lastPathComponent == "env" {
            arguments.append("python3")
        }
        arguments.append(contentsOf: [
            "-c",
            Self.pythonKeychainScript,
            action,
            accountKey,
            legacyTokenURL.path
        ])

        return try await CommandTimeoutExecutor.run(
            commandRunner: commandRunner,
            executableURL: executable,
            arguments: arguments,
            environment: nil,
            timeoutSeconds: timeoutSeconds
        )
    }

    // Tokens stay strictly inside Keychain C APIs and Python process memory; never printed to stdout/stderr or written to disk.
    private static let pythonKeychainScript = """
    import os
    import sys
    import keyring
    from keyring.errors import PasswordDeleteError

    action = sys.argv[1]
    account_key = sys.argv[2].strip().lower()
    legacy_path = sys.argv[3]

    active_service = "google-colab-cli"
    active_user = "oauth_token"
    vault_service = "com.comfycolab.accounts"

    if action == "save":
        token = keyring.get_password(active_service, active_user)
        if not token and os.path.isfile(legacy_path):
            with open(legacy_path, "r", encoding="utf-8") as handle:
                token = handle.read().strip()
        if not token:
            sys.stderr.write("MISSING_ACTIVE_TOKEN\\n")
            sys.exit(2)
        keyring.set_password(vault_service, account_key, token)
        sys.exit(0)
    elif action == "restore":
        token = keyring.get_password(vault_service, account_key)
        if not token:
            sys.stderr.write("MISSING_SAVED_TOKEN\\n")
            sys.exit(3)
        keyring.set_password(active_service, active_user, token)
        if os.path.exists(legacy_path):
            try:
                os.remove(legacy_path)
            except OSError:
                pass
        sys.exit(0)
    elif action == "delete":
        try:
            keyring.delete_password(vault_service, account_key)
        except PasswordDeleteError:
            pass
        sys.exit(0)
    elif action == "exists":
        token = keyring.get_password(vault_service, account_key)
        sys.exit(0 if token else 1)
    else:
        sys.stderr.write("UNKNOWN_ACTION\\n")
        sys.exit(4)
    """
}
