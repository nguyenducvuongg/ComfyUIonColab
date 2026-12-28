import Foundation

/// Authentication status for `google-colab-cli` (`colab whoami` / `colab usage`).
public enum ColabAuthStatus: Equatable, Sendable {
    case unknown
    case checking
    case signedOut
    case signedIn(email: String, provider: String, expiresIn: String?, usageSummary: String?)
    case error(String)

    public var isSignedIn: Bool {
        if case .signedIn = self {
            return true
        }
        return false
    }

    public var email: String? {
        if case .signedIn(let email, _, _, _) = self {
            return email
        }
        return nil
    }
}

/// Structured compute-unit consumption snapshot parsed from `colab usage`.
public struct ColabComputeUsage: Equatable, Hashable, Codable, Sendable {
    public let balance: Double
    public let usageRatePerHour: Double
    public let activeAssignments: Int
    public let fetchedAt: Date
    public let rawSummary: String?

    public init(
        balance: Double,
        usageRatePerHour: Double,
        activeAssignments: Int,
        fetchedAt: Date = Date(),
        rawSummary: String? = nil
    ) {
        self.balance = balance
        self.usageRatePerHour = usageRatePerHour
        self.activeAssignments = activeAssignments
        self.fetchedAt = fetchedAt
        self.rawSummary = rawSummary
    }

    public var estimatedHoursRemaining: Double? {
        guard usageRatePerHour > 0.001, balance >= 0 else {
            return nil
        }
        return balance / usageRatePerHour
    }

    public var formattedCompactSummary: String {
        String(format: "%.2f CU · %.2f/hr", balance, usageRatePerHour)
    }
}

/// Errors emitted during explicit Google Colab account sign-out operations.
public enum ColabAuthError: Error, Equatable, Sendable, LocalizedError {
    case signOutFailed(String)

    public var errorDescription: String? {
        switch self {
        case .signOutFailed(let detail):
            return detail
        }
    }
}

/// Checks whether a stored OAuth token exists locally without triggering interactive login prompts.
public protocol KeychainTokenProbing: Sendable {
    func hasStoredOAuthToken() -> Bool
}

/// Checks `~/.config/colab-cli/token.json` or macOS Keychain metadata (`security find-generic-password` without `-w`).
public struct SecurityKeychainTokenProbe: KeychainTokenProbing, Sendable {
    private let legacyTokenURL: URL
    private let serviceName: String
    private let accountName: String

    public init(
        legacyTokenURL: URL = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".config/colab-cli/token.json"),
        serviceName: String = "google-colab-cli",
        accountName: String = "oauth_token"
    ) {
        self.legacyTokenURL = legacyTokenURL
        self.serviceName = serviceName
        self.accountName = accountName
    }

    public func hasStoredOAuthToken() -> Bool {
        if FileManager.default.fileExists(atPath: legacyTokenURL.path) {
            return true
        }

        let process = Process()
        process.executableURL = URL(fileURLWithPath: "/usr/bin/security")
        process.arguments = ["find-generic-password", "-s", serviceName, "-a", accountName]
        process.standardOutput = FileHandle.nullDevice
        process.standardError = FileHandle.nullDevice

        do {
            try process.run()
            process.waitUntilExit()
            return process.terminationStatus == 0
        } catch {
            return false
        }
    }
}

/// Queries authentication identity and signs out via `colab whoami`, `colab usage`, and `colab logout`.
public protocol ColabAuthServicing: Sendable {
    func checkAuthStatus(colabBinaryURL: URL) async -> ColabAuthStatus
    func checkAuthStatusWithUsage(colabBinaryURL: URL) async -> (status: ColabAuthStatus, usage: ColabComputeUsage?)
    func fetchComputeUsage(colabBinaryURL: URL) async -> ColabComputeUsage?
    func signOut(colabBinaryURL: URL) async throws
}

public extension ColabAuthServicing {
    func fetchComputeUsage(colabBinaryURL: URL) async -> ColabComputeUsage? {
        nil
    }

    func checkAuthStatusWithUsage(colabBinaryURL: URL) async -> (status: ColabAuthStatus, usage: ColabComputeUsage?) {
        let status = await checkAuthStatus(colabBinaryURL: colabBinaryURL)
        guard case .signedIn = status else {
            return (status, nil)
        }
        let usage = await fetchComputeUsage(colabBinaryURL: colabBinaryURL)
        return (status, usage)
    }
}

public struct ColabAuthService: ColabAuthServicing, Sendable {
    private let commandRunner: any PreFlightCommandRunning
    private let tokenProbe: any KeychainTokenProbing
    private let commandTimeoutSeconds: TimeInterval
    private let usageTimeoutSeconds: TimeInterval
    private let logoutTimeoutSeconds: TimeInterval

    public init(
        commandRunner: any PreFlightCommandRunning = SystemPreFlightCommandRunner(),
        tokenProbe: any KeychainTokenProbing = SecurityKeychainTokenProbe(),
        commandTimeoutSeconds: TimeInterval = 12.0,
        usageTimeoutSeconds: TimeInterval = 8.0,
        logoutTimeoutSeconds: TimeInterval = 10.0
    ) {
        self.commandRunner = commandRunner
        self.tokenProbe = tokenProbe
        self.commandTimeoutSeconds = max(0.1, commandTimeoutSeconds)
        self.usageTimeoutSeconds = max(0.1, usageTimeoutSeconds)
        self.logoutTimeoutSeconds = max(0.1, logoutTimeoutSeconds)
    }

    public func checkAuthStatus(colabBinaryURL: URL) async -> ColabAuthStatus {
        await checkAuthStatusWithUsage(colabBinaryURL: colabBinaryURL).status
    }

    public func checkAuthStatusWithUsage(colabBinaryURL: URL) async -> (status: ColabAuthStatus, usage: ColabComputeUsage?) {
        guard tokenProbe.hasStoredOAuthToken() else {
            return (.signedOut, nil)
        }

        do {
            let whoamiResult = try await CommandTimeoutExecutor.run(
                commandRunner: commandRunner,
                executableURL: colabBinaryURL,
                arguments: ["whoami"],
                environment: nil,
                timeoutSeconds: commandTimeoutSeconds
            )
            let combined = PTYOutputParser.stripANSI(whoamiResult.stdout + "\n" + whoamiResult.stderr)
            let parsed = Self.parseWhoamiOutput(combined, exitCode: whoamiResult.exitCode)

            guard case .signedIn(let email, let provider, let expiresIn, _) = parsed else {
                return (parsed, nil)
            }

            let usageOutput = await fetchUsageOutput(colabBinaryURL: colabBinaryURL)
            let usageSummary = usageOutput.flatMap { Self.parseUsageSummary($0.cleaned, exitCode: $0.exitCode) }
            let structuredUsage = usageOutput.flatMap { Self.parseComputeUsage($0.cleaned, exitCode: $0.exitCode) }
            return (
                .signedIn(
                    email: email,
                    provider: provider,
                    expiresIn: expiresIn,
                    usageSummary: usageSummary
                ),
                structuredUsage
            )
        } catch {
            return (.error(error.localizedDescription), nil)
        }
    }

    public func signOut(colabBinaryURL: URL) async throws {
        let result = try await CommandTimeoutExecutor.run(
            commandRunner: commandRunner,
            executableURL: colabBinaryURL,
            arguments: ["logout"],
            environment: nil,
            timeoutSeconds: logoutTimeoutSeconds
        )

        let combined = PTYOutputParser.stripANSI(result.stdout + "\n" + result.stderr)
        let lower = combined.lowercased()
        let alreadySignedOut = lower.contains("already logged out")
        guard result.exitCode == 0 || alreadySignedOut else {
            let detail = combined.trimmingCharacters(in: .whitespacesAndNewlines)
            throw ColabAuthError.signOutFailed(detail.isEmpty ? "colab logout exited with code \(result.exitCode)" : detail)
        }
    }

    public func fetchComputeUsage(colabBinaryURL: URL) async -> ColabComputeUsage? {
        guard let output = await fetchUsageOutput(colabBinaryURL: colabBinaryURL) else {
            return nil
        }
        return Self.parseComputeUsage(output.cleaned, exitCode: output.exitCode)
    }

    private func fetchUsageSummaryIfAvailable(colabBinaryURL: URL) async -> String? {
        guard let output = await fetchUsageOutput(colabBinaryURL: colabBinaryURL) else {
            return nil
        }
        return Self.parseUsageSummary(output.cleaned, exitCode: output.exitCode)
    }

    private func fetchUsageOutput(colabBinaryURL: URL) async -> (cleaned: String, exitCode: Int32)? {
        do {
            let usageResult = try await CommandTimeoutExecutor.run(
                commandRunner: commandRunner,
                executableURL: colabBinaryURL,
                arguments: ["usage"],
                environment: nil,
                timeoutSeconds: usageTimeoutSeconds
            )
            let combined = PTYOutputParser.stripANSI(usageResult.stdout + "\n" + usageResult.stderr)
            return (combined, usageResult.exitCode)
        } catch {
            return nil
        }
    }

    /// Parses stdout/stderr from `colab whoami` into `.signedIn`, `.signedOut`, or `.error`.
    public static func parseWhoamiOutput(_ output: String, exitCode: Int32) -> ColabAuthStatus {
        let cleaned = PTYOutputParser.stripANSI(output)
        let lower = cleaned.lowercased()

        if containsAuthPromptOrSignedOutMarker(lower) {
            return .signedOut
        }

        var email: String?
        var provider: String?
        var expiresIn: String?

        for rawLine in cleaned.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let colonIndex = line.firstIndex(of: ":") else { continue }
            let key = line[..<colonIndex]
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            let value = line[line.index(after: colonIndex)...]
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !value.isEmpty else { continue }

            switch key {
            case "email":
                email = value
            case "auth provider":
                provider = value
            case "expires in":
                expiresIn = value
            default:
                break
            }
        }

        if let email, !email.isEmpty, exitCode == 0 {
            return .signedIn(
                email: email,
                provider: provider ?? "oauth2",
                expiresIn: expiresIn,
                usageSummary: nil
            )
        }

        if exitCode == 0 {
            return .signedOut
        }

        let trimmed = cleaned.trimmingCharacters(in: .whitespacesAndNewlines)
        return .error(trimmed.isEmpty ? "colab whoami exited with code \(exitCode)" : trimmed)
    }

    /// Parses `colab usage` output into structured balance, burn rate, and assignment counts.
    public static func parseComputeUsage(
        _ output: String,
        exitCode: Int32,
        fetchedAt: Date = Date()
    ) -> ColabComputeUsage? {
        guard exitCode == 0 else { return nil }
        let cleaned = PTYOutputParser.stripANSI(output)
        let lower = cleaned.lowercased()
        guard !containsAuthPromptOrSignedOutMarker(lower) else {
            return nil
        }

        var balance: Double?
        var usageRate: Double = 0
        var activeAssignments: Int = 0

        for rawLine in cleaned.split(whereSeparator: \.isNewline) {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard let colonIndex = line.firstIndex(of: ":") else { continue }
            let key = line[..<colonIndex]
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .lowercased()
            let valuePart = String(line[line.index(after: colonIndex)...])
                .trimmingCharacters(in: .whitespacesAndNewlines)

            switch key {
            case "current balance":
                balance = extractFirstDouble(from: valuePart)
            case "usage rate":
                if let rate = extractFirstDouble(from: valuePart) {
                    usageRate = rate
                }
            case "active assignments":
                if let count = extractFirstInt(from: valuePart) {
                    activeAssignments = count
                }
            default:
                break
            }
        }

        guard let balance else {
            return nil
        }

        return ColabComputeUsage(
            balance: balance,
            usageRatePerHour: usageRate,
            activeAssignments: activeAssignments,
            fetchedAt: fetchedAt,
            rawSummary: parseUsageSummary(cleaned, exitCode: exitCode)
        )
    }

    private static func extractFirstDouble(from text: String) -> Double? {
        let pattern = #"[-+]?\d+(?:\.\d+)?"#
        guard let range = text.range(of: pattern, options: .regularExpression) else {
            return nil
        }
        return Double(text[range])
    }

    private static func extractFirstInt(from text: String) -> Int? {
        let pattern = #"-?\d+"#
        guard let range = text.range(of: pattern, options: .regularExpression) else {
            return nil
        }
        return Int(text[range])
    }

    /// Extracts a concise single-line summary from `colab usage` output when non-error output is returned.
    public static func parseUsageSummary(_ output: String, exitCode: Int32) -> String? {
        guard exitCode == 0 else { return nil }
        let cleaned = PTYOutputParser.stripANSI(output)
        let lower = cleaned.lowercased()
        guard !containsAuthPromptOrSignedOutMarker(lower) else {
            return nil
        }

        let parts = cleaned
            .split(whereSeparator: \.isNewline)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard !parts.isEmpty else { return nil }

        let joined = parts.joined(separator: " • ")
        if joined.count > 160 {
            return String(joined.prefix(157)) + "..."
        }
        return joined
    }

    static func containsAuthPromptOrSignedOutMarker(_ lowercasedOutput: String) -> Bool {
        lowercasedOutput.contains("to authorize colab-cli") ||
            lowercasedOutput.contains("visit this url") ||
            lowercasedOutput.contains("enter the authorization code") ||
            lowercasedOutput.contains("aborted.") ||
            lowercasedOutput.contains("not logged in") ||
            lowercasedOutput.contains("not authenticated")
    }
}
