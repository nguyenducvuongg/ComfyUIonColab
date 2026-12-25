import Foundation

/// Starts `comfycolab start-training` over the already-established SSH `ControlMaster` (no new tunnel).
public protocol TrainingLaunching: Sendable {
    func launch(
        _ request: TrainingJobRequest,
        engine: LoRATrainingEngine,
        controlPath: String
    ) async throws -> TrainingJobResult
}

public struct ControlMasterTrainingLauncher: TrainingLaunching, Sendable {
    public let executor: any ControlMasterExecuting
    public let driveDataPath: String
    public let timeoutSeconds: TimeInterval

    public init(
        executor: any ControlMasterExecuting,
        driveDataPath: String,
        timeoutSeconds: TimeInterval = 60
    ) {
        self.executor = executor
        self.driveDataPath = driveDataPath
        self.timeoutSeconds = timeoutSeconds
    }

    public func launch(
        _ request: TrainingJobRequest,
        engine: LoRATrainingEngine,
        controlPath: String
    ) async throws -> TrainingJobResult {
        let resolvedEngine = request.engine ?? engine
        let command = SSHCommandBuilder.buildStartTrainingPayload(
            driveDataPath: driveDataPath,
            engine: resolvedEngine
        )
        let result = try await executor.run(
            controlPath: controlPath,
            remoteCommand: command,
            stdinData: Data(request.encodedJSONString().utf8),
            timeoutSeconds: timeoutSeconds
        )
        return TrainingJobResult.parse(stdout: result.stdoutString, stderr: result.stderrString)
    }
}

public extension TrainingJobResult {
    /// Reads the last JSON line printed by `start-training`; falls back to a descriptive failure.
    static func parse(stdout: String, stderr: String = "") -> TrainingJobResult {
        let decoder = JSONDecoder()
        let lines = stdout
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.hasPrefix("{") }

        for line in lines.reversed() {
            if let data = line.data(using: .utf8),
               let decoded = try? decoder.decode(TrainingJobResult.self, from: data) {
                return decoded
            }
        }

        let detail = [stderr, stdout]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty }
        return TrainingJobResult(ok: false, error: detail ?? "Không nhận được phản hồi từ start-training.")
    }
}
