import Foundation
import XCTest
@testable import ComfyColabCore

private struct StubTokenProbe: KeychainTokenProbing, Sendable {
    let hasToken: Bool

    func hasStoredOAuthToken() -> Bool {
        hasToken
    }
}

private final class StubAuthCommandRunner: PreFlightCommandRunning, @unchecked Sendable {
    private let lock = NSLock()
    private var _invocations: [[String]] = []
    private let handler: @Sendable ([String]) throws -> PreFlightCommandResult

    init(handler: @escaping @Sendable ([String]) throws -> PreFlightCommandResult) {
        self.handler = handler
    }

    var invocations: [[String]] {
        lock.lock()
        defer { lock.unlock() }
        return _invocations
    }

    func run(
        executableURL: URL,
        arguments: [String],
        environment: [String: String]?
    ) throws -> PreFlightCommandResult {
        lock.lock()
        _invocations.append(arguments)
        lock.unlock()
        return try handler(arguments)
    }
}

final class ColabAuthServiceTests: XCTestCase {
    private let dummyColabURL = URL(fileURLWithPath: "/Users/tester/.local/bin/colab")

    func testMergedGUIEnvironmentPrependsStandardPathsWithoutDuplicates() {
        let env = ProcessEnvironmentBuilder.mergedGUIEnvironment(
            base: [
                "PATH": "/custom/bin:/usr/bin:/opt/homebrew/bin",
                "LANG": "vi_VN.UTF-8"
            ],
            extra: [
                "CUSTOM_VAR": "1",
                "PYTHONUNBUFFERED": "0"
            ],
            homeDirectoryPath: "/Users/alice/"
        )

        XCTAssertEqual(env["PYTHONUTF8"], "1")
        XCTAssertEqual(env["PYTHONUNBUFFERED"], "0")
        XCTAssertEqual(env["LANG"], "vi_VN.UTF-8")
        XCTAssertEqual(env["LC_ALL"], "en_US.UTF-8")
        XCTAssertEqual(env["CUSTOM_VAR"], "1")

        let pathParts = (env["PATH"] ?? "").split(separator: ":").map(String.init)
        XCTAssertEqual(
            pathParts,
            [
                "/Users/alice/.local/bin",
                "/opt/homebrew/bin",
                "/opt/homebrew/sbin",
                "/usr/local/bin",
                "/usr/bin",
                "/bin",
                "/usr/sbin",
                "/sbin",
                "/custom/bin"
            ]
        )
    }

    func testCheckAuthStatusShortCircuitsWhenNoTokenStored() async {
        let runner = StubAuthCommandRunner { _ in
            XCTFail("colab CLI should not be invoked when Keychain probe reports no token")
            return PreFlightCommandResult(exitCode: 0)
        }
        let service = ColabAuthService(
            commandRunner: runner,
            tokenProbe: StubTokenProbe(hasToken: false)
        )

        let status = await service.checkAuthStatus(colabBinaryURL: dummyColabURL)
        XCTAssertEqual(status, .signedOut)
        XCTAssertTrue(runner.invocations.isEmpty)
    }

    func testCheckAuthStatusParsesWhoamiAndUsageWhenSignedIn() async {
        let runner = StubAuthCommandRunner { args in
            switch args.first {
            case "whoami":
                return PreFlightCommandResult(
                    exitCode: 0,
                    stdout: "\u{1B}[32mAuth provider:\u{1B}[0m oauth2\nEmail:         studio@example.com\nExpires in:    55m\n"
                )
            case "usage":
                return PreFlightCommandResult(
                    exitCode: 0,
                    stdout: "Compute units remaining: 88.5\n"
                )
            default:
                return PreFlightCommandResult(exitCode: 1)
            }
        }
        let service = ColabAuthService(
            commandRunner: runner,
            tokenProbe: StubTokenProbe(hasToken: true)
        )

        let status = await service.checkAuthStatus(colabBinaryURL: dummyColabURL)
        XCTAssertEqual(
            status,
            .signedIn(
                email: "studio@example.com",
                provider: "oauth2",
                expiresIn: "55m",
                usageSummary: "Compute units remaining: 88.5"
            )
        )
        XCTAssertTrue(status.isSignedIn)
        XCTAssertEqual(status.email, "studio@example.com")
        XCTAssertEqual(runner.invocations, [["whoami"], ["usage"]])
    }

    func testCheckAuthStatusHandlesUsageFailureAndOAuthPromptMarkers() async {
        let signedInNoUsageRunner = StubAuthCommandRunner { args in
            if args == ["whoami"] {
                return PreFlightCommandResult(
                    exitCode: 0,
                    stdout: "Auth provider: oauth2\nEmail: creator@example.com\n"
                )
            }
            return PreFlightCommandResult(exitCode: 1, stderr: "usage unavailable")
        }
        let service1 = ColabAuthService(
            commandRunner: signedInNoUsageRunner,
            tokenProbe: StubTokenProbe(hasToken: true)
        )
        let status1 = await service1.checkAuthStatus(colabBinaryURL: dummyColabURL)
        XCTAssertEqual(
            status1,
            .signedIn(
                email: "creator@example.com",
                provider: "oauth2",
                expiresIn: nil,
                usageSummary: nil
            )
        )

        let signedOutPromptRunner = StubAuthCommandRunner { _ in
            PreFlightCommandResult(
                exitCode: 1,
                stdout: "To authorize colab-cli, visit this URL in any browser:\nhttps://accounts.google.com/o/oauth2/auth\n",
                stderr: "Aborted.\n"
            )
        }
        let service2 = ColabAuthService(
            commandRunner: signedOutPromptRunner,
            tokenProbe: StubTokenProbe(hasToken: true)
        )
        let status2 = await service2.checkAuthStatus(colabBinaryURL: dummyColabURL)
        XCTAssertEqual(status2, .signedOut)

        let errorRunner = StubAuthCommandRunner { _ in
            PreFlightCommandResult(exitCode: 1, stderr: "socket unreachable")
        }
        let service3 = ColabAuthService(
            commandRunner: errorRunner,
            tokenProbe: StubTokenProbe(hasToken: true)
        )
        let status3 = await service3.checkAuthStatus(colabBinaryURL: dummyColabURL)
        XCTAssertEqual(status3, .error("socket unreachable"))
    }

    func testSignOutHandlesSuccessAlreadyLoggedOutAndFailure() async throws {
        let okRunner = StubAuthCommandRunner { _ in
            PreFlightCommandResult(exitCode: 0, stdout: "[colab] Logged out.\n")
        }
        let okService = ColabAuthService(commandRunner: okRunner, tokenProbe: StubTokenProbe(hasToken: true))
        try await okService.signOut(colabBinaryURL: dummyColabURL)
        XCTAssertEqual(okRunner.invocations, [["logout"]])

        let alreadyOutRunner = StubAuthCommandRunner { _ in
            PreFlightCommandResult(exitCode: 1, stdout: "[colab] Already logged out.\n")
        }
        let alreadyService = ColabAuthService(commandRunner: alreadyOutRunner, tokenProbe: StubTokenProbe(hasToken: false))
        try await alreadyService.signOut(colabBinaryURL: dummyColabURL)

        let failRunner = StubAuthCommandRunner { _ in
            PreFlightCommandResult(exitCode: 2, stderr: "keychain locked")
        }
        let failService = ColabAuthService(commandRunner: failRunner, tokenProbe: StubTokenProbe(hasToken: true))
        do {
            try await failService.signOut(colabBinaryURL: dummyColabURL)
            XCTFail("Expected signOut to throw on non-zero failure")
        } catch let err as ColabAuthError {
            XCTAssertEqual(err, .signOutFailed("keychain locked"))
        }
    }

    func testParseComputeUsageStandardZeroRateANSIEscapesAndError() {
        let now = Date(timeIntervalSince1970: 1_700_000_000)
        let standard = """
        Current balance: 142.50 compute units
        Usage rate: 2.50/hr
        Active assignments: 1
        """
        let parsed = ColabAuthService.parseComputeUsage(standard, exitCode: 0, fetchedAt: now)
        XCTAssertNotNil(parsed)
        XCTAssertEqual(parsed?.balance ?? 0, 142.50, accuracy: 0.001)
        XCTAssertEqual(parsed?.usageRatePerHour ?? 0, 2.50, accuracy: 0.001)
        XCTAssertEqual(parsed?.activeAssignments, 1)
        XCTAssertEqual(parsed?.estimatedHoursRemaining ?? 0, 57.0, accuracy: 0.001)
        XCTAssertEqual(parsed?.fetchedAt, now)

        let ansiZeroRate = "\u{001B}[32mCurrent balance: 99.00 compute units\u{001B}[0m\nUsage rate: 0.00/hr\nActive assignments: 0\n"
        let zeroParsed = ColabAuthService.parseComputeUsage(ansiZeroRate, exitCode: 0, fetchedAt: now)
        XCTAssertNotNil(zeroParsed)
        XCTAssertEqual(zeroParsed?.balance ?? 0, 99.0, accuracy: 0.001)
        XCTAssertEqual(zeroParsed?.usageRatePerHour ?? 0, 0.0, accuracy: 0.001)
        XCTAssertEqual(zeroParsed?.activeAssignments, 0)
        XCTAssertNil(zeroParsed?.estimatedHoursRemaining)

        XCTAssertNil(ColabAuthService.parseComputeUsage(standard, exitCode: 1, fetchedAt: now))
        XCTAssertNil(
            ColabAuthService.parseComputeUsage(
                "To authorize colab-cli, visit this URL in any browser: https://accounts.google.com/...",
                exitCode: 0,
                fetchedAt: now
            )
        )
    }

    func testKeychainVaultResolvesPythonExecutableFromShebang() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("comfycolab-vault-shebang-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let pythonURL = tmpDir.appendingPathComponent("python3")
        try "#!/bin/sh\nexit 0\n".write(to: pythonURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: pythonURL.path)

        let colabURL = tmpDir.appendingPathComponent("colab")
        try "#!\(pythonURL.path)\nimport sys\n".write(to: colabURL, atomically: true, encoding: .utf8)

        let resolved = KeychainColabAccountVault.resolvePythonExecutable(fromColabURL: colabURL)
        XCTAssertEqual(resolved.path, pythonURL.path)

        let fallbackColabURL = tmpDir.appendingPathComponent("colab-missing-shebang")
        try "#!/nonexistent/path/python3\n".write(to: fallbackColabURL, atomically: true, encoding: .utf8)
        let fallback = KeychainColabAccountVault.resolvePythonExecutable(fromColabURL: fallbackColabURL)
        XCTAssertEqual(fallback.path, "/usr/bin/env")
    }

    func testKeychainVaultIsolatesAndRestoresSessionsJSON() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("comfycolab-vault-sessions-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let activeSessionsURL = tmpDir.appendingPathComponent("config/sessions.json")
        let legacyTokenURL = tmpDir.appendingPathComponent("config/token.json")
        let stashDir = tmpDir.appendingPathComponent("stash", isDirectory: true)

        try FileManager.default.createDirectory(
            at: activeSessionsURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )

        let vault = KeychainColabAccountVault(
            commandRunner: StubAuthCommandRunner { _ in PreFlightCommandResult(exitCode: 0) },
            activeSessionsURL: activeSessionsURL,
            legacyTokenURL: legacyTokenURL,
            stashedSessionsDirectoryURL: stashDir
        )

        let aliceData = Data("{\"account\":\"alice\"}".utf8)
        try aliceData.write(to: activeSessionsURL)
        try vault.stashActiveSessionsFile(forEmail: "Alice@Example.com")

        let aliceStashURL = vault.stashedSessionsURL(forEmail: "alice@example.com")
        XCTAssertTrue(FileManager.default.fileExists(atPath: aliceStashURL.path))
        let attrs = try FileManager.default.attributesOfItem(atPath: aliceStashURL.path)
        XCTAssertEqual(attrs[.posixPermissions] as? NSNumber, NSNumber(value: 0o600))

        try vault.clearActiveSessionsFile()
        XCTAssertFalse(FileManager.default.fileExists(atPath: activeSessionsURL.path))

        let bobData = Data("{\"account\":\"bob\"}".utf8)
        try bobData.write(to: activeSessionsURL)
        try vault.stashActiveSessionsFile(forEmail: "bob@example.com")

        try vault.restoreSessionsFile(forEmail: "alice@example.com")
        XCTAssertEqual(try Data(contentsOf: activeSessionsURL), aliceData)

        // Restoring an account with no stashed sessions removes active sessions.json so sessions never bleed across accounts.
        try vault.restoreSessionsFile(forEmail: "carol@example.com")
        XCTAssertFalse(FileManager.default.fileExists(atPath: activeSessionsURL.path))

        vault.removeStashedSessionsFile(forEmail: "alice@example.com")
        XCTAssertFalse(FileManager.default.fileExists(atPath: aliceStashURL.path))
    }

    func testResolvePythonExecutableHandlesSpacesAndRejectsShellWrappers() throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("comfycolab spaces dir \(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let spacedPythonURL = tmpDir.appendingPathComponent("python3")
        try "#!/bin/sh\nexit 0\n".write(to: spacedPythonURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: spacedPythonURL.path)

        let spacedColabURL = tmpDir.appendingPathComponent("colab-spaced")
        try "#!\(spacedPythonURL.path)\n".write(to: spacedColabURL, atomically: true, encoding: .utf8)
        XCTAssertEqual(KeychainColabAccountVault.resolvePythonExecutable(fromColabURL: spacedColabURL).path, spacedPythonURL.path)

        let shellWrapperURL = tmpDir.appendingPathComponent("colab-shell")
        try "#!/bin/sh\nexec python3 \"$@\"\n".write(to: shellWrapperURL, atomically: true, encoding: .utf8)
        XCTAssertEqual(KeychainColabAccountVault.resolvePythonExecutable(fromColabURL: shellWrapperURL).path, "/usr/bin/env")
    }

    func testCheckAuthStatusWithUsageInvokesColabUsageOnce() async {
        let runner = StubAuthCommandRunner { args in
            if args == ["whoami"] {
                return PreFlightCommandResult(
                    exitCode: 0,
                    stdout: "Auth provider: oauth2\nEmail: pro@example.com\nExpires in: 59m\n",
                    stderr: ""
                )
            }
            if args == ["usage"] {
                return PreFlightCommandResult(
                    exitCode: 0,
                    stdout: "Current balance: 42.5 CU\nUsage rate: 2.0/hr\nActive assignments: 1\n",
                    stderr: ""
                )
            }
            return PreFlightCommandResult(exitCode: 1, stdout: "", stderr: "unexpected args")
        }

        let service = ColabAuthService(
            commandRunner: runner,
            tokenProbe: StubTokenProbe(hasToken: true),
            commandTimeoutSeconds: 2.0,
            usageTimeoutSeconds: 2.0,
            logoutTimeoutSeconds: 2.0
        )

        let (status, usage) = await service.checkAuthStatusWithUsage(colabBinaryURL: dummyColabURL)
        guard case .signedIn(let email, _, _, let summary) = status else {
            return XCTFail("Expected signedIn, got \(status)")
        }
        XCTAssertEqual(email, "pro@example.com")
        XCTAssertNotNil(summary)
        XCTAssertEqual(usage?.balance ?? 0, 42.5, accuracy: 0.001)
        XCTAssertEqual(runner.invocations.filter { $0 == ["usage"] }.count, 1)
    }
}
