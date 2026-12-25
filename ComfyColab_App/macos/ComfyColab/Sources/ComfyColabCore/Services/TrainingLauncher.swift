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
        if let data = RemoteJSONLine.lastObjectData(in: stdout),
           let decoded = try? JSONDecoder().decode(TrainingJobResult.self, from: data) {
            return decoded
        }
        return TrainingJobResult(ok: false, error: RemoteJSONLine.failureDetail(stdout: stdout, stderr: stderr, fallback: "Không nhận được phản hồi từ start-training."))
    }
}

/// Starts `comfycolab auto-caption` over the already-established SSH `ControlMaster` (no new tunnel).
public protocol AutoCaptionLaunching: Sendable {
    func start(
        _ request: AutoCaptionRequest,
        engine: LoRATrainingEngine,
        controlPath: String
    ) async throws -> AutoCaptionJobResult
}

public struct ControlMasterAutoCaptionLauncher: AutoCaptionLaunching, Sendable {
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

    public func start(
        _ request: AutoCaptionRequest,
        engine: LoRATrainingEngine,
        controlPath: String
    ) async throws -> AutoCaptionJobResult {
        let command = SSHCommandBuilder.buildAutoCaptionPayload(
            driveDataPath: driveDataPath,
            engine: engine
        )
        let result = try await executor.run(
            controlPath: controlPath,
            remoteCommand: command,
            stdinData: Data(request.encodedJSONString().utf8),
            timeoutSeconds: timeoutSeconds
        )
        return AutoCaptionJobResult.parse(stdout: result.stdoutString, stderr: result.stderrString)
    }
}

public extension AutoCaptionJobResult {
    /// Reads the last JSON line printed by `auto-caption`; falls back to a descriptive failure.
    static func parse(stdout: String, stderr: String = "") -> AutoCaptionJobResult {
        if let data = RemoteJSONLine.lastObjectData(in: stdout),
           let decoded = try? JSONDecoder().decode(AutoCaptionJobResult.self, from: data) {
            return decoded
        }
        return AutoCaptionJobResult(ok: false, error: RemoteJSONLine.failureDetail(stdout: stdout, stderr: stderr, fallback: "Không nhận được phản hồi từ auto-caption."))
    }
}

/// Shared parser for commands that print exactly one JSON object as their last stdout line.
enum RemoteJSONLine {
    static func lastObjectData(in stdout: String) -> Data? {
        let lines = stdout
            .split(separator: "\n")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { $0.hasPrefix("{") }
        for line in lines.reversed() {
            if let data = line.data(using: .utf8),
               (try? JSONSerialization.jsonObject(with: data)) != nil {
                return data
            }
        }
        return nil
    }

    static func failureDetail(stdout: String, stderr: String, fallback: String) -> String {
        [stderr, stdout]
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .first { !$0.isEmpty } ?? fallback
    }
}
