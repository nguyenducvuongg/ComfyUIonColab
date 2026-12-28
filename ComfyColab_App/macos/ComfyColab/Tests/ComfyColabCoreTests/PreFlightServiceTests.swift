import Foundation
import XCTest
@testable import ComfyColabCore

private final class MockPreFlightCommandRunner: PreFlightCommandRunning, @unchecked Sendable {
    struct RecordedInvocation: Equatable {
        let executablePath: String
        let arguments: [String]
        let environment: [String: String]?
    }

    private let lock = NSLock()
    private var _invocations: [RecordedInvocation] = []
    private let handler: @Sendable (URL, [String], [String: String]?) throws -> PreFlightCommandResult

    var invocations: [RecordedInvocation] {
        lock.lock()
        defer { lock.unlock() }
        return _invocations
    }

    init(handler: @escaping @Sendable (URL, [String], [String: String]?) throws -> PreFlightCommandResult) {
        self.handler = handler
    }

    func run(executableURL: URL, arguments: [String], environment: [String: String]?) throws -> PreFlightCommandResult {
        lock.lock()
        _invocations.append(RecordedInvocation(
            executablePath: executableURL.path,
            arguments: arguments,
            environment: environment
        ))
        lock.unlock()
        return try handler(executableURL, arguments, environment)
    }
}

final class PreFlightServiceTests: XCTestCase {
    private func makeTempDirectory() throws -> URL {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("PreFlightServiceTests-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    @discardableResult
    private func createExecutable(named name: String, in directory: URL) throws -> URL {
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let fileURL = directory.appendingPathComponent(name)
        let created = FileManager.default.createFile(
            atPath: fileURL.path,
            contents: Data("#!/bin/sh\nexit 0\n".utf8),
            attributes: [.posixPermissions: 0o755]
        )
        XCTAssertTrue(created)
        return fileURL
    }

    func testResolveColabAbsolutePathAndPreserveSettings() throws {
        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let binDir = tmpDir.appendingPathComponent("bin")
        try FileManager.default.createDirectory(at: binDir, withIntermediateDirectories: true)
        let colabBin = binDir.appendingPathComponent("colab")
        FileManager.default.createFile(atPath: colabBin.path, contents: Data("#!/bin/sh\n".utf8), attributes: [.posixPermissions: 0o755])

        let service = PreFlightService(homeDirectory: tmpDir, extraSearchDirectories: [binDir])
        let resolved = service.resolveBinaryPath(named: "colab", searchPaths: [binDir], envPath: nil)
        XCTAssertEqual(resolved?.path, colabBin.path)

        let settingsURL = tmpDir.appendingPathComponent(".config/colab-cli/settings.json")
        try FileManager.default.createDirectory(at: settingsURL.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"custom_flag": true, "enable_update_check": true}"#.utf8).write(to: settingsURL)

        try service.ensureSettingsDisableUpdateCheck(settingsURL: settingsURL)
        let updated = try JSONSerialization.jsonObject(with: Data(contentsOf: settingsURL)) as? [String: Any]
        XCTAssertEqual(updated?["enable_update_check"] as? Bool, false)
        XCTAssertEqual(updated?["custom_flag"] as? Bool, true)
    }

    func testResolveBinaryPathIgnoresNonExecutableAndSearchesEnvPathFallback() throws {
        let tmpDir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let primaryDir = tmpDir.appendingPathComponent("primary", isDirectory: true)
        let fallbackDir = tmpDir.appendingPathComponent("fallback", isDirectory: true)
        try FileManager.default.createDirectory(at: primaryDir, withIntermediateDirectories: true)

        // Non-executable file and a directory named "colab" must be skipped.
        let nonExec = primaryDir.appendingPathComponent("colab")
        FileManager.default.createFile(
            atPath: nonExec.path,
            contents: Data("not executable".utf8),
            attributes: [.posixPermissions: 0o644]
        )

        let subdirNamedTool = primaryDir.appendingPathComponent("uv", isDirectory: true)
        try FileManager.default.createDirectory(at: subdirNamedTool, withIntermediateDirectories: true)

        let expectedColab = try createExecutable(named: "colab", in: fallbackDir)
        let expectedUV = try createExecutable(named: "uv", in: fallbackDir)

        let service = PreFlightService(
            homeDirectory: tmpDir,
            extraSearchDirectories: [],
            standardSearchDirectories: [],
            environmentPath: nil
        )

        XCTAssertNil(service.resolveBinaryPath(named: "colab", searchPaths: [primaryDir], envPath: nil))
        XCTAssertNil(service.resolveBinaryPath(named: "uv", searchPaths: [primaryDir], envPath: nil))

        let resolvedColab = service.resolveBinaryPath(
            named: "colab",
            searchPaths: [primaryDir],
            envPath: ":\(fallbackDir.path):"
        )
        let resolvedUV = service.resolveBinaryPath(
            named: "uv",
            searchPaths: [primaryDir],
            envPath: fallbackDir.path
        )
        XCTAssertEqual(resolvedColab?.path, expectedColab.path)
        XCTAssertEqual(resolvedUV?.path, expectedUV.path)
    }

    func testInspectEnvironmentReflectsAllPrerequisites() throws {
        let tmpDir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let binDir = tmpDir.appendingPathComponent("bin", isDirectory: true)
        try FileManager.default.createDirectory(at: binDir, withIntermediateDirectories: true)

        let service = PreFlightService(
            homeDirectory: tmpDir,
            extraSearchDirectories: [binDir],
            standardSearchDirectories: [],
            environmentPath: nil
        )

        let emptyReport = service.inspectEnvironment()
        XCTAssertNil(emptyReport.colabBinaryURL)
        XCTAssertNil(emptyReport.uvBinaryURL)
        XCTAssertFalse(emptyReport.hasSSHKey)
        XCTAssertFalse(emptyReport.updateCheckDisabled)
        XCTAssertFalse(emptyReport.isReady)

        let colabURL = try createExecutable(named: "colab", in: binDir)
        let uvURL = try createExecutable(named: "uv", in: binDir)
        let sshDir = tmpDir.appendingPathComponent(".ssh", isDirectory: true)
        try FileManager.default.createDirectory(at: sshDir, withIntermediateDirectories: true)
        try Data("PRIVATE".utf8).write(to: sshDir.appendingPathComponent("id_ed25519"))
        try Data("PUBLIC".utf8).write(to: sshDir.appendingPathComponent("id_ed25519.pub"))
        try service.ensureSettingsDisableUpdateCheck()

        let readyReport = service.inspectEnvironment()
        XCTAssertEqual(readyReport.colabBinaryURL?.path, colabURL.path)
        XCTAssertEqual(readyReport.uvBinaryURL?.path, uvURL.path)
        XCTAssertTrue(readyReport.hasSSHKey)
        XCTAssertTrue(readyReport.updateCheckDisabled)
        XCTAssertTrue(readyReport.isReady)
    }

    func testInstallColabCLIInvokesUVToolInstallAndHandlesFailures() async throws {
        let tmpDir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let localBinDir = tmpDir.appendingPathComponent(".local/bin", isDirectory: true)
        try FileManager.default.createDirectory(at: localBinDir, withIntermediateDirectories: true)

        // 1. Missing uv throws AppError.unknown
        let runnerMissing = MockPreFlightCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 0)
        }
        let serviceWithoutUV = PreFlightService(
            homeDirectory: tmpDir,
            extraSearchDirectories: [],
            standardSearchDirectories: [localBinDir],
            environmentPath: nil,
            commandRunner: runnerMissing
        )
        do {
            _ = try await serviceWithoutUV.installColabCLI()
            XCTFail("Expected installColabCLI to throw when uv is missing")
        } catch let error as AppError {
            guard case .unknown(let detail) = error else {
                return XCTFail("Unexpected AppError: \(error)")
            }
            XCTAssertTrue(detail.lowercased().contains("uv"))
        }
        XCTAssertTrue(runnerMissing.invocations.isEmpty)

        // 2. Successful uv invocation installs colab into ~/.local/bin
        let uvURL = try createExecutable(named: "uv", in: localBinDir)
        let runnerSuccess = MockPreFlightCommandRunner { _, _, _ in
            let colabURL = localBinDir.appendingPathComponent("colab")
            FileManager.default.createFile(
                atPath: colabURL.path,
                contents: Data("#!/bin/sh\n".utf8),
                attributes: [.posixPermissions: 0o755]
            )
            return PreFlightCommandResult(exitCode: 0, stdout: "Installed google-colab-cli", stderr: "")
        }
        let serviceWithUV = PreFlightService(
            homeDirectory: tmpDir,
            extraSearchDirectories: [],
            standardSearchDirectories: [localBinDir],
            environmentPath: nil,
            commandRunner: runnerSuccess
        )

        let installedURL = try await serviceWithUV.installColabCLI()
        XCTAssertEqual(installedURL.path, localBinDir.appendingPathComponent("colab").path)
        XCTAssertEqual(runnerSuccess.invocations.count, 1)
        XCTAssertEqual(runnerSuccess.invocations[0].executablePath, uvURL.path)
        XCTAssertEqual(runnerSuccess.invocations[0].arguments, ["tool", "install", "google-colab-cli"])
        XCTAssertEqual(runnerSuccess.invocations[0].environment?["HOME"], tmpDir.path)

        // 3. Non-zero exit code from uv surfaces AppError
        let runnerFailure = MockPreFlightCommandRunner { _, _, _ in
            PreFlightCommandResult(exitCode: 1, stdout: "", stderr: "network error")
        }
        let serviceFailing = PreFlightService(
            homeDirectory: tmpDir,
            extraSearchDirectories: [],
            standardSearchDirectories: [localBinDir],
            environmentPath: nil,
            commandRunner: runnerFailure
        )
        do {
            _ = try await serviceFailing.installColabCLI()
            XCTFail("Expected installColabCLI to throw on non-zero exit")
        } catch let error as AppError {
            guard case .unknown(let detail) = error else {
                return XCTFail("Unexpected AppError: \(error)")
            }
            XCTAssertTrue(detail.contains("network error"))
        }
    }

    func testEnsureEd25519KeyGeneratesWithPermissionsAndPreservesExisting() throws {
        let tmpDir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let service = PreFlightService(homeDirectory: tmpDir)
        let keyURL = try service.ensureEd25519Key()

        let sshDir = tmpDir.appendingPathComponent(".ssh", isDirectory: true)
        let pubKeyURL = sshDir.appendingPathComponent("id_ed25519.pub")
        XCTAssertEqual(keyURL.path, sshDir.appendingPathComponent("id_ed25519").path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: keyURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: pubKeyURL.path))

        let dirAttrs = try FileManager.default.attributesOfItem(atPath: sshDir.path)
        let dirPerms = (dirAttrs[.posixPermissions] as? NSNumber)?.intValue
        XCTAssertEqual(dirPerms, 0o700)

        let keyAttrs = try FileManager.default.attributesOfItem(atPath: keyURL.path)
        let keyPerms = (keyAttrs[.posixPermissions] as? NSNumber)?.intValue
        XCTAssertEqual(keyPerms, 0o600)

        let pubContents = try String(contentsOf: pubKeyURL, encoding: .utf8)
        XCTAssertTrue(pubContents.hasPrefix("ssh-ed25519 "))

        // Calling again must preserve the existing keypair rather than overwriting it.
        let originalPrivateData = try Data(contentsOf: keyURL)
        let secondKeyURL = try service.ensureEd25519Key()
        XCTAssertEqual(secondKeyURL.path, keyURL.path)
        XCTAssertEqual(try Data(contentsOf: keyURL), originalPrivateData)
    }

    func testEnsureEd25519KeyRejectsIncompleteKeypair() throws {
        let tmpDir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let sshDir = tmpDir.appendingPathComponent(".ssh", isDirectory: true)
        try FileManager.default.createDirectory(at: sshDir, withIntermediateDirectories: true)
        try Data("ORPHAN_PRIVATE_KEY".utf8).write(to: sshDir.appendingPathComponent("id_ed25519"))

        let service = PreFlightService(homeDirectory: tmpDir)
        XCTAssertThrowsError(try service.ensureEd25519Key()) { error in
            guard case AppError.sshKeyGenerationFailed = error else {
                return XCTFail("Expected sshKeyGenerationFailed, got \(error)")
            }
        }
    }

    func testEnsureSettingsDisableUpdateCheckCreatesNewFileAndRejectsCorruptJSON() throws {
        let tmpDir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let service = PreFlightService(homeDirectory: tmpDir)
        try service.ensureSettingsDisableUpdateCheck()

        let defaultSettingsURL = tmpDir.appendingPathComponent(".config/colab-cli/settings.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: defaultSettingsURL.path))
        let created = try JSONSerialization.jsonObject(with: Data(contentsOf: defaultSettingsURL)) as? [String: Any]
        XCTAssertEqual(created?["enable_update_check"] as? Bool, false)

        // Corrupt JSON should fail rather than silently overwriting user configuration.
        let corruptURL = tmpDir.appendingPathComponent("corrupt.json")
        try Data("{not valid json".utf8).write(to: corruptURL)
        XCTAssertThrowsError(try service.ensureSettingsDisableUpdateCheck(settingsURL: corruptURL))
    }

    func testSystemPreFlightCommandRunnerCapturesStdoutStderrAndExitCode() throws {
        let runner = SystemPreFlightCommandRunner()
        let result = try runner.run(
            executableURL: URL(fileURLWithPath: "/bin/sh"),
            arguments: ["-c", "printf 'out-payload'; printf 'err-payload' >&2; exit 7"],
            environment: nil
        )
        XCTAssertEqual(result.exitCode, 7)
        XCTAssertEqual(result.stdout, "out-payload")
        XCTAssertEqual(result.stderr, "err-payload")
    }

    func testEnsureEd25519KeyAsyncGeneratesKeyOffMainActor() async throws {
        let tmpDir = try makeTempDirectory()
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let fakeKeygenURL = tmpDir.appendingPathComponent("fake-ssh-keygen")
        let script = """
        #!/bin/sh
        out_path=""
        while [ "$#" -gt 0 ]; do
          if [ "$1" = "-f" ]; then
            out_path="$2"
            break
          fi
          shift
        done
        printf 'PRIVATE-KEY' > "$out_path"
        printf 'ssh-ed25519 AAAAC3NzaC1lZDI1NTE5 test@local\n' > "${out_path}.pub"
        exit 0
        """
        try script.write(to: fakeKeygenURL, atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: fakeKeygenURL.path)

        let service = PreFlightService(homeDirectory: tmpDir, sshKeygenURL: fakeKeygenURL)
        let generatedURL = try await service.ensureEd25519KeyAsync()
        XCTAssertEqual(generatedURL.path, service.privateKeyURL.path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: service.publicKeyURL.path))
    }
}
