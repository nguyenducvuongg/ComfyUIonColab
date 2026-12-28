import Foundation
import XCTest
@testable import ComfyColabCore

private final class MockControlMasterExecutor: ControlMasterExecuting, @unchecked Sendable {
    struct RunInvocation {
        let controlPath: String
        let remoteCommand: String
        let stdinData: Data?
    }

    private let lock = NSLock()
    var invocations: [RunInvocation] = []
    var streamedUploadArgs: [[String]] = []
    var downloadDataToWrite: Data = Data("raw-binary".utf8)
    var streamStdoutDelayNanoseconds: UInt64 = 0
    var runHandler: ((String, Data?) -> ControlMasterCommandResult)?

    func run(
        controlPath: String,
        remoteCommand: String,
        stdinData: Data?,
        timeoutSeconds: TimeInterval
    ) async throws -> ControlMasterCommandResult {
        let handler: ((String, Data?) -> ControlMasterCommandResult)? = lock.withLock {
            invocations.append(RunInvocation(controlPath: controlPath, remoteCommand: remoteCommand, stdinData: stdinData))
            return runHandler
        }
        if let handler {
            return handler(remoteCommand, stdinData)
        }
        return ControlMasterCommandResult(exitCode: 0, stdout: Data("{}".utf8), stderr: Data())
    }

    func streamStdout(
        controlPath: String,
        remoteCommand: String,
        destinationURL: URL,
        onBytesWritten: (@Sendable (Int64) -> Void)?
    ) async throws -> Int32 {
        let (data, delayNs): (Data, UInt64) = lock.withLock {
            invocations.append(RunInvocation(controlPath: controlPath, remoteCommand: remoteCommand, stdinData: nil))
            return (downloadDataToWrite, streamStdoutDelayNanoseconds)
        }
        if delayNs > 0 {
            try await Task.sleep(nanoseconds: delayNs)
        }
        try data.write(to: destinationURL, options: .atomic)
        onBytesWritten?(Int64(data.count))
        return 0
    }

    func streamStdin(
        controlPath: String,
        remoteCommand: String,
        sourceProcessExecutable: URL,
        sourceArguments: [String],
        onBytesRead: (@Sendable (Int64) -> Void)?
    ) async throws -> ControlMasterCommandResult {
        lock.withLock {
            invocations.append(RunInvocation(controlPath: controlPath, remoteCommand: remoteCommand, stdinData: nil))
            streamedUploadArgs.append(sourceArguments)
        }
        onBytesRead?(256)
        return ControlMasterCommandResult(
            exitCode: 0,
            stdout: Data(#"{"dest":"training/datasets","extracted_files":1,"total_bytes":256}"#.utf8),
            stderr: Data()
        )
    }
}

@MainActor
final class DriveFileServiceTests: XCTestCase {
    func testListCreateRenameDeletePreviewSaveDownloadAndUpload() async throws {
        let mockExecutor = MockControlMasterExecutor()
        mockExecutor.runHandler = { remoteCommand, stdinData in
            if remoteCommand.contains("drive-fs") && remoteCommand.contains("'list'") {
                let payload = """
                {
                  "path": "",
                  "parent": null,
                  "entries": [
                    {"name": "models", "rel_path": "models", "is_dir": true, "size_bytes": 0, "modified_ts": 100, "kind": "folder", "is_protected": true},
                    {"name": "notes.txt", "rel_path": "notes.txt", "is_dir": false, "size_bytes": 12, "modified_ts": 200, "kind": "text", "is_protected": false}
                  ],
                  "disk": {"drive_free_bytes": 5000, "drive_total_bytes": 10000, "nvme_free_bytes": 20000, "nvme_total_bytes": 50000}
                }
                """
                return ControlMasterCommandResult(exitCode: 0, stdout: Data(payload.utf8))
            }
            if remoteCommand.contains("'preview'") {
                let payload = #"{"kind":"text","rel_path":"notes.txt","text":"hello lora","truncated":false,"size_bytes":10}"#
                return ControlMasterCommandResult(exitCode: 0, stdout: Data(payload.utf8))
            }
            if remoteCommand.contains("'write-text'") {
                XCTAssertEqual(String(data: stdinData ?? Data(), encoding: .utf8), "updated caption")
                return ControlMasterCommandResult(exitCode: 0, stdout: Data(#"{"written":"notes.txt","size_bytes":15}"#.utf8))
            }
            return ControlMasterCommandResult(exitCode: 0, stdout: Data("{}".utf8))
        }

        let service = DriveFileService(executor: mockExecutor)
        do {
            _ = try await service.listDirectory()
            XCTFail("Expected notConnected before binding")
        } catch let err as DriveFileError {
            XCTAssertEqual(err, .notConnected)
        }

        service.bindConnection(controlPath: "/tmp/comfycolab-test.sock", driveRootPath: "/content/drive/MyDrive/ComfyUI_Data")
        XCTAssertTrue(service.isConnected)

        let listed = try await service.listDirectory(relPath: "")
        XCTAssertEqual(listed.entries.count, 2)
        XCTAssertEqual(service.childrenByPath[""]?.count, 2)
        XCTAssertEqual(service.diskStats?.driveFreeBytes, 5000)

        let preview = try await service.loadPreview(relPath: "notes.txt")
        XCTAssertEqual(preview.kind, .text)
        XCTAssertEqual(preview.text, "hello lora")

        try await service.saveTextFile(relPath: "notes.txt", content: "updated caption")
        let createdPath = try await service.createTextFile(
            in: "training/datasets",
            filename: "new_caption.txt",
            content: "updated caption"
        )
        XCTAssertEqual(createdPath, "training/datasets/new_caption.txt")
        do {
            _ = try await service.createTextFile(in: "training/datasets", filename: "../bad.txt", content: "")
            XCTFail("Expected invalidPath for filename with traversal")
        } catch let err as DriveFileError {
            XCTAssertEqual(err, .invalidPath("../bad.txt"))
        }

        try await service.createFolder(parentRelPath: "", name: "custom_datasets")
        try await service.rename(relPath: "notes.txt", newName: "caption.txt")
        try await service.delete(relPath: "caption.txt", recursive: false)
        let deletedCount = try await service.deleteMultiple([
            (relPath: "training/datasets/new_caption.txt", isDir: false),
            (relPath: "custom_datasets", isDir: true)
        ])
        XCTAssertEqual(deletedCount, 2)

        let tmpDir = FileManager.default.temporaryDirectory.appendingPathComponent("drive-dl-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: tmpDir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmpDir) }

        let downloadDest = tmpDir.appendingPathComponent("downloaded.bin")
        try await service.downloadFile(relPath: "notes.txt", to: downloadDest)
        XCTAssertEqual(try Data(contentsOf: downloadDest), Data("raw-binary".utf8))

        let localUpload = tmpDir.appendingPathComponent("sample.png")
        try Data("png".utf8).write(to: localUpload)
        try await service.uploadLocalURLs([localUpload], to: "training/datasets")
        XCTAssertEqual(mockExecutor.streamedUploadArgs.count, 1)
        XCTAssertEqual(mockExecutor.streamedUploadArgs[0].last, "sample.png")

        do {
            _ = try await service.listDirectory(relPath: "../escape")
            XCTFail("Expected invalidPath")
        } catch let err as DriveFileError {
            XCTAssertEqual(err, .invalidPath("../escape"))
        }

        service.clearConnection()
        XCTAssertFalse(service.isConnected)
        XCTAssertTrue(service.childrenByPath.isEmpty)
    }

    func testCancelActiveTransferPropagatesCancellationToExecutor() async throws {
        let mockExecutor = MockControlMasterExecutor()
        mockExecutor.streamStdoutDelayNanoseconds = 5_000_000_000

        let service = DriveFileService(executor: mockExecutor)
        service.bindConnection(controlPath: "/tmp/comfy_cm", driveRootPath: "/content/drive/MyDrive/ComfyUI_Data")

        let destURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("comfycolab-cancel-\(UUID().uuidString).bin")
        defer { try? FileManager.default.removeItem(at: destURL) }

        let clock = ContinuousClock()
        let start = clock.now
        let downloadTask = Task {
            try await service.downloadFile(relPath: "notes.txt", to: destURL)
        }

        try await Task.sleep(nanoseconds: 60_000_000)
        service.cancelActiveTransfer()

        do {
            try await downloadTask.value
            XCTFail("Expected DriveFileError.cancelled")
        } catch let err as DriveFileError {
            XCTAssertEqual(err, .cancelled)
        }

        let elapsed = start.duration(to: clock.now)
        XCTAssertLessThan(elapsed, .seconds(2))
    }

    func testDeleteEvictsCachedNestedSubtrees() async throws {
        let mockExecutor = MockControlMasterExecutor()
        mockExecutor.runHandler = { remoteCommand, _ in
            if remoteCommand.contains("'list'") && remoteCommand.contains("'dir/sub'") {
                return ControlMasterCommandResult(
                    exitCode: 0,
                    stdout: Data(#"{"path":"dir/sub","parent":"dir","entries":[{"name":"leaf.txt","rel_path":"dir/sub/leaf.txt","is_dir":false,"size_bytes":5,"modified_ts":1,"kind":"text","is_protected":false}],"disk":{"drive_free_bytes":5000,"drive_total_bytes":10000,"nvme_free_bytes":20000,"nvme_total_bytes":50000}}"#.utf8),
                    stderr: Data()
                )
            }
            if remoteCommand.contains("'list'") && remoteCommand.contains("'dir'") {
                return ControlMasterCommandResult(
                    exitCode: 0,
                    stdout: Data(#"{"path":"dir","parent":"","entries":[{"name":"sub","rel_path":"dir/sub","is_dir":true,"size_bytes":0,"modified_ts":1,"kind":"folder","is_protected":false}],"disk":{"drive_free_bytes":5000,"drive_total_bytes":10000,"nvme_free_bytes":20000,"nvme_total_bytes":50000}}"#.utf8),
                    stderr: Data()
                )
            }
            if remoteCommand.contains("'list'") {
                return ControlMasterCommandResult(
                    exitCode: 0,
                    stdout: Data(#"{"path":"","parent":null,"entries":[],"disk":{"drive_free_bytes":5000,"drive_total_bytes":10000,"nvme_free_bytes":20000,"nvme_total_bytes":50000}}"#.utf8),
                    stderr: Data()
                )
            }
            return ControlMasterCommandResult(exitCode: 0, stdout: Data("{}".utf8), stderr: Data())
        }

        let service = DriveFileService(executor: mockExecutor)
        service.bindConnection(controlPath: "/tmp/comfy_cm", driveRootPath: "/content/drive/MyDrive/ComfyUI_Data")

        _ = try await service.listDirectory(relPath: "dir")
        _ = try await service.listDirectory(relPath: "dir/sub")
        XCTAssertNotNil(service.childrenByPath["dir"])
        XCTAssertNotNil(service.childrenByPath["dir/sub"])

        try await service.delete(relPath: "dir", recursive: true)
        XCTAssertNil(service.childrenByPath["dir"])
        XCTAssertNil(service.childrenByPath["dir/sub"])
    }
}
