import Foundation
import XCTest
@testable import ComfyColabCore

final class ControlMasterExecutorTests: XCTestCase {
    func testRunPreservesBinaryStdoutAndStdinWithoutPTYMangling() async throws {
        let executor = SystemControlMasterExecutor(
            executableURL: URL(fileURLWithPath: "/bin/sh"),
            validateControlSocketExists: false,
            argumentBuilder: { _, remoteCommand in
                ["-c", remoteCommand]
            }
        )

        let binaryInput = Data([0x00, 0x0A, 0x0D, 0x0A, 0xFF, 0x42, 0x7F])
        let result = try await executor.run(
            controlPath: "/tmp/mock-control.sock",
            remoteCommand: "cat",
            stdinData: binaryInput,
            timeoutSeconds: 5.0
        )

        XCTAssertEqual(result.exitCode, 0)
        XCTAssertEqual(result.stdout, binaryInput)
    }

    func testStreamStdoutWritesExactBytesAtomicallyAndTracksProgress() async throws {
        let tmpDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("cm-stream-out-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let destination = tmpDir.appendingPathComponent("sample.bin")
        let executor = SystemControlMasterExecutor(
            executableURL: URL(fileURLWithPath: "/usr/bin/python3"),
            validateControlSocketExists: false,
            argumentBuilder: { _, remoteCommand in
                ["-c", remoteCommand]
            }
        )

        let expectedBytes = Data((0..<4096).map { UInt8($0 % 251) })
        let pythonScript = "import sys; sys.stdout.buffer.write(bytes(i % 251 for i in range(4096)))"

        let progressRecorder = LockedBytesRecorder()
        let code = try await executor.streamStdout(
            controlPath: "/tmp/mock.sock",
            remoteCommand: pythonScript,
            destinationURL: destination,
            onBytesWritten: { bytes in
                progressRecorder.record(bytes)
            }
        )

        XCTAssertEqual(code, 0)
        let saved = try Data(contentsOf: destination)
        XCTAssertEqual(saved, expectedBytes)
        XCTAssertEqual(progressRecorder.lastValue, Int64(expectedBytes.count))
    }

    func testStreamStdinForwardsSourceProcessOutputToDestinationProcess() async throws {
        let executor = SystemControlMasterExecutor(
            executableURL: URL(fileURLWithPath: "/usr/bin/python3"),
            validateControlSocketExists: false,
            argumentBuilder: { _, remoteCommand in
                ["-c", remoteCommand]
            }
        )

        let progressRecorder = LockedBytesRecorder()
        let result = try await executor.streamStdin(
            controlPath: "/tmp/mock.sock",
            remoteCommand: "import sys, hashlib; data = sys.stdin.buffer.read(); print(hashlib.sha256(data).hexdigest(), end='')",
            sourceProcessExecutable: URL(fileURLWithPath: "/usr/bin/printf"),
            sourceArguments: ["comfycolab-tar-stream"],
            onBytesRead: { bytes in
                progressRecorder.record(bytes)
            }
        )

        XCTAssertEqual(result.exitCode, 0)
        XCTAssertEqual(progressRecorder.lastValue, Int64("comfycolab-tar-stream".utf8.count))
        XCTAssertEqual(result.stdoutString.count, 64)
    }

    func testRunThrowsControlSocketUnavailableWhenMissingOnDisk() async {
        let executor = SystemControlMasterExecutor(validateControlSocketExists: true)
        do {
            _ = try await executor.run(
                controlPath: "/tmp/nonexistent-comfycolab-socket-\(UUID().uuidString).sock",
                remoteCommand: "echo ok",
                stdinData: nil,
                timeoutSeconds: 2.0
            )
            XCTFail("Expected controlSocketUnavailable")
        } catch let error as ControlMasterError {
            XCTAssertEqual(error, .controlSocketUnavailable)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testRunThrowsTimedOutWhenProcessExceedsDeadline() async {
        let executor = SystemControlMasterExecutor(
            executableURL: URL(fileURLWithPath: "/bin/sh"),
            validateControlSocketExists: false,
            argumentBuilder: { _, remoteCommand in
                ["-c", remoteCommand]
            }
        )

        do {
            _ = try await executor.run(
                controlPath: "/tmp/mock.sock",
                remoteCommand: "sleep 3",
                stdinData: nil,
                timeoutSeconds: 0.15
            )
            XCTFail("Expected timedOut")
        } catch let error as ControlMasterError {
            if case .timedOut = error {
                // Expected
            } else {
                XCTFail("Unexpected ControlMasterError: \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testRunEscalatesToSIGKILLWhenProcessIgnoresSIGTERM() async {
        let executor = SystemControlMasterExecutor(
            executableURL: URL(fileURLWithPath: "/bin/sh"),
            validateControlSocketExists: false,
            sigkillGraceSeconds: 0.15,
            argumentBuilder: { _, remoteCommand in
                ["-c", remoteCommand]
            }
        )

        let startedAt = Date()
        do {
            _ = try await executor.run(
                controlPath: "/tmp/mock.sock",
                remoteCommand: "trap '' TERM; exec sleep 10",
                stdinData: nil,
                timeoutSeconds: 0.15
            )
            XCTFail("Expected timedOut")
        } catch let error as ControlMasterError {
            if case .timedOut = error {
                XCTAssertLessThan(Date().timeIntervalSince(startedAt), 2.0)
            } else {
                XCTFail("Unexpected ControlMasterError: \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testStreamStdinCleansUpSSHProcessWhenSourceExecutableFailsToSpawn() async {
        let executor = SystemControlMasterExecutor(
            executableURL: URL(fileURLWithPath: "/bin/cat"),
            validateControlSocketExists: false,
            sigkillGraceSeconds: 0.15,
            argumentBuilder: { _, _ in [] }
        )

        let startedAt = Date()
        do {
            _ = try await executor.streamStdin(
                controlPath: "/tmp/mock.sock",
                remoteCommand: "ignored",
                sourceProcessExecutable: URL(fileURLWithPath: "/nonexistent/tar-binary-\(UUID().uuidString)"),
                sourceArguments: [],
                onBytesRead: nil
            )
            XCTFail("Expected spawnFailed")
        } catch let error as ControlMasterError {
            if case .spawnFailed = error {
                XCTAssertLessThan(Date().timeIntervalSince(startedAt), 2.0)
            } else {
                XCTFail("Unexpected ControlMasterError: \(error)")
            }
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func testSystemPreFlightCommandRunnerKillsHungProcessOnTimeout() {
        let runner = SystemPreFlightCommandRunner(sigkillGraceSeconds: 0.15)
        let startedAt = Date()
        XCTAssertThrowsError(
            try runner.run(
                executableURL: URL(fileURLWithPath: "/bin/sh"),
                arguments: ["-c", "trap '' TERM; exec sleep 10"],
                environment: nil,
                timeoutSeconds: 0.15
            )
        ) { error in
            XCTAssertEqual(error as? CommandTimeoutError, .timedOut(0.15))
            XCTAssertLessThan(Date().timeIntervalSince(startedAt), 2.0)
        }
    }
}

private final class LockedBytesRecorder: @unchecked Sendable {
    private let lock = NSLock()
    private var values: [Int64] = []

    func record(_ value: Int64) {
        lock.lock()
        values.append(value)
        lock.unlock()
    }

    var lastValue: Int64? {
        lock.lock()
        defer { lock.unlock() }
        return values.last
    }
}
