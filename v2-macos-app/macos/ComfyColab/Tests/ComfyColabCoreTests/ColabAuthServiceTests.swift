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
}
