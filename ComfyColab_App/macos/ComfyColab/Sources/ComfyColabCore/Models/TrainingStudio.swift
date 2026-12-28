import Foundation

/// Setup report emitted by `[COMFYCOLAB_TRAINING_PREPARED:...]` after the runtime is ready but before a trainer starts.
public struct TrainingSetupReport: Codable, Equatable, Hashable, Sendable {
    public struct DirectoryEntry: Codable, Equatable, Hashable, Sendable, Identifiable {
        public let path: String
        public let created: Bool

        public var id: String { path }

        public init(path: String, created: Bool) {
            self.path = path
            self.created = created
        }
    }

    public struct DatasetEntry: Codable, Equatable, Hashable, Sendable, Identifiable {
        public let path: String
        public let imageCount: Int
        public let captionCount: Int

        public var id: String { path }
        public var isEmpty: Bool { imageCount == 0 }

        public init(path: String, imageCount: Int, captionCount: Int) {
            self.path = path
            self.imageCount = imageCount
            self.captionCount = captionCount
        }

        private enum CodingKeys: String, CodingKey {
            case path
            case imageCount = "image_count"
            case captionCount = "caption_count"
        }
    }

    public struct TemplateEntry: Codable, Equatable, Hashable, Sendable, Identifiable {
        public let id: String
        public let path: String
        public let engine: LoRATrainingEngine
        public let modelFamily: String

        public init(id: String, path: String, engine: LoRATrainingEngine, modelFamily: String) {
            self.id = id
            self.path = path
            self.engine = engine
            self.modelFamily = modelFamily
        }

        private enum CodingKeys: String, CodingKey {
            case id
            case path
            case engine
            case modelFamily = "model_family"
        }
    }

    public let drivePath: String
    public let engine: LoRATrainingEngine
    public let venvPython: String
    public let dirs: [DirectoryEntry]
    public let datasets: [DatasetEntry]
    public let templates: [TemplateEntry]
    public let webPort: Int
    public let telemetryPort: Int

    public var createdDirectoryCount: Int { dirs.filter(\.created).count }
    public var keptDirectoryCount: Int { dirs.count - createdDirectoryCount }

    public init(
        drivePath: String,
        engine: LoRATrainingEngine,
        venvPython: String,
        dirs: [DirectoryEntry],
        datasets: [DatasetEntry],
        templates: [TemplateEntry],
        webPort: Int,
        telemetryPort: Int
    ) {
        self.drivePath = drivePath
        self.engine = engine
        self.venvPython = venvPython
        self.dirs = dirs
        self.datasets = datasets
        self.templates = templates
        self.webPort = webPort
        self.telemetryPort = telemetryPort
    }

    private enum CodingKeys: String, CodingKey {
        case drivePath = "drive_path"
        case engine
        case venvPython = "venv_python"
        case dirs
        case datasets
        case templates
        case webPort = "web_port"
        case telemetryPort = "telemetry_port"
    }

    /// Decodes a base64url body (no padding, `-_` alphabet) into the setup report.
    public static func decodePreparedMarker(_ body: String) -> TrainingSetupReport? {
        let trimmed = body.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }

        var normalized = trimmed
            .replacingOccurrences(of: "-", with: "+")
            .replacingOccurrences(of: "_", with: "/")
        let remainder = normalized.count % 4
        if remainder > 0 {
            normalized += String(repeating: "=", count: 4 - remainder)
        }
        guard let data = Data(base64Encoded: normalized) else { return nil }
        return try? JSONDecoder().decode(TrainingSetupReport.self, from: data)
    }

    /// Scans command output for the newest `[COMFYCOLAB_TRAINING_PREPARED:...]` marker.
    public static func decodeLatestPreparedMarker(in text: String) -> TrainingSetupReport? {
        let pattern = #"\[COMFYCOLAB_TRAINING_PREPARED:([^\]]+)\]"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return nil }
        let range = NSRange(text.startIndex..<text.endIndex, in: text)
        let matches = regex.matches(in: text, range: range)
        for match in matches.reversed() {
            guard let bodyRange = Range(match.range(at: 1), in: text) else { continue }
            if let report = decodePreparedMarker(String(text[bodyRange])) {
                return report
            }
        }
        return nil
    }
}

/// Studio lifecycle after the pre-connect choice, driven by the prepared marker and telemetry.
public enum TrainingStudioPhase: Equatable, Sendable {
    case inactive
    case preparing
    case awaitingConfiguration(TrainingSetupReport)
    case launching
    case running
    case completed(String?)
    case failed(String)

    /// True only while the setup succeeded and no trainer has been launched.
    public var canCompose: Bool {
        if case .awaitingConfiguration = self { return true }
        return false
    }

    public var setupReport: TrainingSetupReport? {
        if case .awaitingConfiguration(let report) = self { return report }
        return nil
    }

    public var isProgress: Bool {
        switch self {
        case .launching, .running, .completed, .failed:
            return true
        default:
            return false
        }
    }
}

/// Fully resolved training parameters sent to `comfycolab start-training`.
public struct TrainingJobParams: Codable, Equatable, Sendable {
    public var modelFamily: LoRAModelFamily
    public var objective: LoRATrainingObjective
    public var datasetRelativePath: String
    public var triggerWord: String
    public var runName: String
    public var rank: Int
    public var alpha: Int
    public var learningRate: String
    public var steps: Int
    public var resolutionOrFrames: String
    public var persistHuggingFaceCache: Bool
    public var autoStopOnComplete: Bool
    public var postCompleteGraceMinutes: Int

    public init(
        modelFamily: LoRAModelFamily,
        objective: LoRATrainingObjective,
        datasetRelativePath: String,
        triggerWord: String,
        runName: String,
        rank: Int,
        alpha: Int,
        learningRate: String,
        steps: Int,
        resolutionOrFrames: String,
        persistHuggingFaceCache: Bool,
        autoStopOnComplete: Bool = true,
        postCompleteGraceMinutes: Int = 5
    ) {
        self.modelFamily = modelFamily
        self.objective = objective
        self.datasetRelativePath = datasetRelativePath
        self.triggerWord = triggerWord
        self.runName = runName
        self.rank = rank
        self.alpha = alpha
        self.learningRate = learningRate
        self.steps = steps
        self.resolutionOrFrames = resolutionOrFrames
        self.persistHuggingFaceCache = persistHuggingFaceCache
        self.autoStopOnComplete = autoStopOnComplete
        self.postCompleteGraceMinutes = postCompleteGraceMinutes
    }

    private enum CodingKeys: String, CodingKey {
        case modelFamily = "model_family"
        case objective
        case datasetRelativePath = "dataset_rel_path"
        case triggerWord = "trigger_word"
        case runName = "run_name"
        case rank
        case alpha
        case learningRate = "learning_rate"
        case steps
        case resolutionOrFrames = "resolution_or_frames"
        case persistHuggingFaceCache = "persist_hf_cache"
        case autoStopOnComplete = "auto_stop_on_complete"
        case postCompleteGraceMinutes = "post_complete_grace_minutes"
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        // Python normalizes families by its snake_case key, not the Swift case name (`zImage` vs `zimage`).
        try container.encode(modelFamily.pythonKey, forKey: .modelFamily)
        try container.encode(objective.rawValue, forKey: .objective)
        try container.encode(datasetRelativePath, forKey: .datasetRelativePath)
        try container.encode(triggerWord, forKey: .triggerWord)
        try container.encode(runName, forKey: .runName)
        try container.encode(rank, forKey: .rank)
        try container.encode(alpha, forKey: .alpha)
        try container.encode(learningRate, forKey: .learningRate)
        try container.encode(steps, forKey: .steps)
        try container.encode(resolutionOrFrames, forKey: .resolutionOrFrames)
        try container.encode(persistHuggingFaceCache, forKey: .persistHuggingFaceCache)
        try container.encode(autoStopOnComplete, forKey: .autoStopOnComplete)
        try container.encode(postCompleteGraceMinutes, forKey: .postCompleteGraceMinutes)
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let familyKey = try container.decode(String.self, forKey: .modelFamily)
        let family = LoRAModelFamily.allCases.first { $0.pythonKey == familyKey } ?? .flux
        self.init(
            modelFamily: family,
            objective: try container.decode(LoRATrainingObjective.self, forKey: .objective),
            datasetRelativePath: try container.decode(String.self, forKey: .datasetRelativePath),
            triggerWord: try container.decode(String.self, forKey: .triggerWord),
            runName: try container.decode(String.self, forKey: .runName),
            rank: try container.decode(Int.self, forKey: .rank),
            alpha: try container.decode(Int.self, forKey: .alpha),
            learningRate: try container.decode(String.self, forKey: .learningRate),
            steps: try container.decode(Int.self, forKey: .steps),
            resolutionOrFrames: try container.decode(String.self, forKey: .resolutionOrFrames),
            persistHuggingFaceCache: try container.decode(Bool.self, forKey: .persistHuggingFaceCache),
            autoStopOnComplete: try container.decodeIfPresent(Bool.self, forKey: .autoStopOnComplete) ?? true,
            postCompleteGraceMinutes: try container.decodeIfPresent(Int.self, forKey: .postCompleteGraceMinutes) ?? 5
        )
    }

    /// Request payload consumed by `comfycolab start-training --stdin-json`.
    public func jsonObject() -> [String: Any] {
        [
            "model_family": modelFamily.pythonKey,
            "objective": objective.rawValue,
            "dataset_rel_path": datasetRelativePath,
            "trigger_word": triggerWord,
            "run_name": runName,
            "rank": rank,
            "alpha": alpha,
            "learning_rate": learningRate,
            "steps": steps,
            "resolution_or_frames": resolutionOrFrames,
            "persist_hf_cache": persistHuggingFaceCache,
            "auto_stop_on_complete": autoStopOnComplete,
            "post_complete_grace_minutes": postCompleteGraceMinutes,
        ]
    }
}

/// `mode` is `template` (built-in preset resolved in Swift) or `manual` (user-edited form).
public struct TrainingJobRequest: Codable, Equatable, Sendable {
    public let mode: String
    public let templateID: String?
    /// Overrides the session engine when the studio form picked another family's recommended engine.
    public let engine: LoRATrainingEngine?
    public let params: TrainingJobParams

    public init(
        mode: String,
        templateID: String?,
        engine: LoRATrainingEngine? = nil,
        params: TrainingJobParams
    ) {
        self.mode = mode
        self.templateID = templateID
        self.engine = engine
        self.params = params
    }

    private enum CodingKeys: String, CodingKey {
        case mode
        case templateID = "template_id"
        case engine
        case params
    }

    public func encodedJSONString() -> String {
        var payload: [String: Any] = [
            "mode": mode,
            "template_id": templateID as Any,
            "params": params.jsonObject(),
        ]
        if let engine {
            payload["engine"] = engine.rawValue
        }
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
              let text = String(data: data, encoding: .utf8) else {
            return "{\"mode\":\"\(mode)\",\"params\":{}}"
        }
        return text
    }
}

/// One-line JSON printed by `comfycolab start-training`.
public struct TrainingJobResult: Codable, Equatable, Sendable {
    public let ok: Bool
    public let runName: String?
    public let configPath: String?
    public let pid: Int?
    public let error: String?
    public let code: String?

    public init(ok: Bool, runName: String? = nil, configPath: String? = nil, pid: Int? = nil, error: String? = nil, code: String? = nil) {
        self.ok = ok
        self.runName = runName
        self.configPath = configPath
        self.pid = pid
        self.error = error
        self.code = code
    }

    private enum CodingKeys: String, CodingKey {
        case ok
        case runName = "run_name"
        case configPath = "config_path"
        case pid
        case error
        case code
    }
}

/// Reason `Confirm & Train` stays disabled.
public enum TrainingDraftIssue: Equatable, Sendable {
    case missingRunName
    case emptyDataset
    case invalidSteps
    case invalidNumbers
}

public enum TrainingDraftValidation: Equatable, Sendable {
    case valid(TrainingJobParams)
    case invalid(TrainingDraftIssue)
}

/// Editable manual form values, resolved into `TrainingJobParams` only when valid.
public struct TrainingJobDraft: Equatable, Sendable {
    public var modelFamily: LoRAModelFamily
    public var engine: LoRATrainingEngine
    public var objective: LoRATrainingObjective
    /// Child folder name inside the datasets root (e.g. `portrait_hd`), not an absolute path.
    public var datasetPath: String
    public var triggerWord: String
    public var runName: String
    public var rank: Int
    public var alpha: Int
    public var learningRate: String
    public var steps: Int
    public var resolutionOrFrames: String
    public var autoStopOnComplete: Bool
    public var postCompleteGraceMinutes: Int
    public var persistHuggingFaceCache: Bool

    public var datasetsRoot: String
    public var datasets: [TrainingSetupReport.DatasetEntry]

    public init(config: LoRATrainingConfig, report: TrainingSetupReport) {
        let derivedRoot = report.dirs.first { $0.path.hasSuffix("datasets") }?.path
        self.datasetsRoot = derivedRoot ?? LoRATrainingConfig.defaultDatasetRelativePath
        self.datasets = report.datasets
        self.modelFamily = config.modelFamily
        self.engine = config.engine
        self.objective = config.objective
        self.triggerWord = config.triggerWord
        self.runName = ""
        self.rank = 32
        self.alpha = 16
        self.learningRate = "1e-4"
        self.steps = 1200
        self.resolutionOrFrames = Self.defaultResolutionOrFrames(for: config.modelFamily.modality)
        self.autoStopOnComplete = config.autoStopOnComplete
        self.postCompleteGraceMinutes = config.postCompleteGraceMinutes
        self.persistHuggingFaceCache = config.persistHuggingFaceCache
        self.datasetPath = Self.preferredDataset(from: report.datasets, configured: config.datasetRelativePath)
    }

    public mutating func selectDataset(_ path: String) {
        datasetPath = path
    }

    public mutating func updateReport(_ report: TrainingSetupReport) {
        let derivedRoot = report.dirs.first { $0.path.hasSuffix("datasets") }?.path
        datasetsRoot = derivedRoot ?? LoRATrainingConfig.defaultDatasetRelativePath
        datasets = report.datasets
        if !report.datasets.contains(where: { $0.path == datasetPath }) {
            datasetPath = Self.preferredDataset(from: report.datasets, configured: datasetPath)
        }
    }

    public var selectedDataset: TrainingSetupReport.DatasetEntry? {
        datasets.first { $0.path == datasetPath }
    }

    public var validation: TrainingDraftValidation {
        guard let entry = selectedDataset, entry.imageCount > 0 else {
            return .invalid(.emptyDataset)
        }
        let trimmedRun = runName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmedRun.isEmpty else {
            return .invalid(.missingRunName)
        }
        guard steps > 0 else {
            return .invalid(.invalidSteps)
        }
        guard rank > 0, alpha > 0, (Double(learningRate) ?? 0) > 0,
              (!autoStopOnComplete || postCompleteGraceMinutes > 0) else {
            return .invalid(.invalidNumbers)
        }

        let clampedGrace = max(1, min(60, postCompleteGraceMinutes))
        return .valid(TrainingJobParams(
            modelFamily: modelFamily,
            objective: objective,
            datasetRelativePath: "\(datasetsRoot)/\(entry.path)",
            triggerWord: triggerWord.trimmingCharacters(in: .whitespacesAndNewlines),
            runName: trimmedRun,
            rank: rank,
            alpha: alpha,
            learningRate: learningRate.trimmingCharacters(in: .whitespacesAndNewlines),
            steps: steps,
            resolutionOrFrames: resolutionOrFrames.trimmingCharacters(in: .whitespacesAndNewlines),
            persistHuggingFaceCache: persistHuggingFaceCache,
            autoStopOnComplete: autoStopOnComplete,
            postCompleteGraceMinutes: clampedGrace
        ))
    }

    /// Builds the payload only when the draft is valid; `nil` keeps the launch button disabled.
    public func request(mode: String, templateID: String? = nil) -> TrainingJobRequest? {
        guard case .valid(let params) = validation else { return nil }
        return TrainingJobRequest(mode: mode, templateID: templateID, engine: engine, params: params)
    }

    /// Applies one of the built-in Auto presets to this draft.
    public mutating func apply(_ preset: TrainingTemplatePreset) {
        modelFamily = preset.modelFamily
        objective = preset.objective
        engine = preset.modelFamily.recommendedEngine
        rank = preset.rank
        alpha = preset.alpha
        steps = preset.steps
        learningRate = preset.learningRate
        resolutionOrFrames = Self.defaultResolutionOrFrames(for: preset.modelFamily.modality)
        if runName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            runName = datasetPath
        }
    }

    public static func defaultResolutionOrFrames(for modality: LoRAModality) -> String {
        switch modality {
        case .video:
            return "24fps · 49 frames"
        case .audioMusic:
            return "48000Hz"
        case .image:
            return "1024"
        }
    }

    private static func preferredDataset(
        from datasets: [TrainingSetupReport.DatasetEntry],
        configured: String
    ) -> String {
        let configuredChild = configured.split(separator: "/").last.map(String.init) ?? ""
        if datasets.contains(where: { $0.path == configuredChild }) {
            return configuredChild
        }
        return datasets.first(where: { $0.imageCount > 0 })?.path
            ?? datasets.first?.path
            ?? ""
    }
}

/// One-click Auto preset: hyperparameters only; `templateID` travels with the request for provenance.
public struct TrainingTemplatePreset: Identifiable, Equatable, Sendable {
    public let id: String
    public let modelFamily: LoRAModelFamily
    public let objective: LoRATrainingObjective
    public let rank: Int
    public let alpha: Int
    public let steps: Int
    public let learningRate: String

    public init(
        id: String,
        modelFamily: LoRAModelFamily,
        objective: LoRATrainingObjective,
        rank: Int,
        alpha: Int,
        steps: Int,
        learningRate: String
    ) {
        self.id = id
        self.modelFamily = modelFamily
        self.objective = objective
        self.rank = rank
        self.alpha = alpha
        self.steps = steps
        self.learningRate = learningRate
    }

    /// `flux_lora_starter` matches the YAML prepared on Drive; the Krea2 preset is Swift-side only.
    public static let builtIn: [TrainingTemplatePreset] = [
        TrainingTemplatePreset(
            id: "flux_lora_starter",
            modelFamily: .flux,
            objective: .characterConsistency,
            rank: 32,
            alpha: 16,
            steps: 1200,
            learningRate: "1e-4"
        ),
        TrainingTemplatePreset(
            id: "krea2_realistic_skin",
            modelFamily: .krea2,
            objective: .realisticSkinDetail,
            rank: 32,
            alpha: 16,
            steps: 1200,
            learningRate: "1e-4"
        ),
    ]
}
