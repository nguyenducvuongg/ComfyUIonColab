import Foundation
@testable import ComfyColabCore

extension TrainingSetupReport {
    static func fixture(
        engine: LoRATrainingEngine = .aiToolkit,
        datasets: [DatasetEntry]? = nil
    ) -> TrainingSetupReport {
        TrainingSetupReport(
            drivePath: "/content/drive/MyDrive/ComfyUI_Data",
            engine: engine,
            venvPython: "/content/venvs/ai-toolkit/bin/python",
            dirs: [
                DirectoryEntry(path: "training/datasets", created: false),
                DirectoryEntry(path: "training/configs/ai_toolkit", created: true),
            ],
            datasets: datasets ?? [
                DatasetEntry(path: "portrait_hd", imageCount: 12, captionCount: 12),
                DatasetEntry(path: "empty_set", imageCount: 0, captionCount: 0),
            ],
            templates: [
                TemplateEntry(
                    id: "flux_lora_starter",
                    path: "training/configs/ai_toolkit/flux_lora_starter.yaml",
                    engine: engine,
                    modelFamily: "flux"
                ),
            ],
            webPort: 8188,
            telemetryPort: 8199
        )
    }

    func jsonString() -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(self),
              let text = String(data: data, encoding: .utf8) else {
            return "{}"
        }
        return text
    }
}

/// `ControlMasterExecuting` stub that returns a canned `start-training` JSON result.
final class StubTrainingControlMaster: ControlMasterExecuting, @unchecked Sendable {
    private let lock = NSLock()
    private var _commands: [String] = []
    private let outputJSON: String

    var lastCommand: String {
        lock.lock()
        defer { lock.unlock() }
        return _commands.last ?? ""
    }

    var commands: [String] {
        lock.lock()
        defer { lock.unlock() }
        return _commands
    }

    init(outputJSON: String) {
        self.outputJSON = outputJSON
    }

    func run(controlPath: String, remoteCommand: String, stdinData: Data?, timeoutSeconds: TimeInterval) async throws -> ControlMasterCommandResult {
        lock.lock()
        _commands.append(remoteCommand)
        lock.unlock()
        return ControlMasterCommandResult(exitCode: 0, stdout: Data(outputJSON.utf8), stderr: Data())
    }

    func streamStdout(
        controlPath: String,
        remoteCommand: String,
        destinationURL: URL,
        onBytesWritten: (@Sendable (Int64) -> Void)?
    ) async throws -> Int32 {
        lock.lock()
        _commands.append(remoteCommand)
        lock.unlock()
        try Data(outputJSON.utf8).write(to: destinationURL)
        onBytesWritten?(Int64(outputJSON.utf8.count))
        return 0
    }

    func streamStdin(
        controlPath: String,
        remoteCommand: String,
        sourceProcessExecutable: URL,
        sourceArguments: [String],
        onBytesRead: (@Sendable (Int64) -> Void)?
    ) async throws -> ControlMasterCommandResult {
        lock.lock()
        _commands.append(remoteCommand)
        lock.unlock()
        return ControlMasterCommandResult(exitCode: 0, stdout: Data(outputJSON.utf8), stderr: Data())
    }
}
