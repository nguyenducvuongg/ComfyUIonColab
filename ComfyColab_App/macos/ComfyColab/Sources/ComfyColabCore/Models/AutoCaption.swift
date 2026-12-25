import Foundation

/// Caption backend supported by `comfycolab auto-caption`.
public enum CaptionModel: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    /// Florence-2 detailed caption on the Colab GPU (downloads the model once).
    case florence2
    /// No model: writes `<trigger>, photo` so every image has a usable caption instantly.
    case trigger

    public func displayName(language: AppLanguage) -> String {
        switch (self, language) {
        case (.florence2, .vi): return "Florence-2 (GPU)"
        case (.florence2, .en): return "Florence-2 (GPU)"
        case (.trigger, .vi): return "Chỉ trigger word"
        case (.trigger, .en): return "Trigger word only"
        }
    }
}

/// Stdin payload for `comfycolab auto-caption --stdin-json`.
public struct AutoCaptionRequest: Codable, Equatable, Sendable {
    /// Full path relative to the Drive data root, e.g. `training/datasets/portrait_hd`.
    public var datasetRelPath: String
    public var triggerWord: String
    public var model: CaptionModel
    public var overwrite: Bool

    public init(
        datasetRelPath: String,
        triggerWord: String = "",
        model: CaptionModel = .florence2,
        overwrite: Bool = false
    ) {
        self.datasetRelPath = datasetRelPath
        self.triggerWord = triggerWord
        self.model = model
        self.overwrite = overwrite
    }

    private enum CodingKeys: String, CodingKey {
        case datasetRelPath = "dataset_rel_path"
        case triggerWord = "trigger_word"
        case model
        case overwrite
    }

    public func encodedJSONString() -> String {
        let payload: [String: Any] = [
            "dataset_rel_path": datasetRelPath,
            "trigger_word": triggerWord,
            "model": model.rawValue,
            "overwrite": overwrite,
        ]
        guard let data = try? JSONSerialization.data(withJSONObject: payload, options: []),
              let text = String(data: data, encoding: .utf8) else {
            return "{\"dataset_rel_path\":\"\(datasetRelPath)\",\"model\":\"\(model.rawValue)\"}"
        }
        return text
    }
}

/// One-line JSON printed by `comfycolab auto-caption`.
public struct AutoCaptionJobResult: Codable, Equatable, Sendable {
    public let ok: Bool
    public let pid: Int?
    public let model: String?
    public let datasetRelPath: String?
    public let total: Int?
    public let pending: Int?
    public let skipped: Int?
    public let statusFile: String?
    public let message: String?
    public let error: String?
    public let code: String?

    public init(
        ok: Bool,
        pid: Int? = nil,
        model: String? = nil,
        datasetRelPath: String? = nil,
        total: Int? = nil,
        pending: Int? = nil,
        skipped: Int? = nil,
        statusFile: String? = nil,
        message: String? = nil,
        error: String? = nil,
        code: String? = nil
    ) {
        self.ok = ok
        self.pid = pid
        self.model = model
        self.datasetRelPath = datasetRelPath
        self.total = total
        self.pending = pending
        self.skipped = skipped
        self.statusFile = statusFile
        self.message = message
        self.error = error
        self.code = code
    }

    private enum CodingKeys: String, CodingKey {
        case ok
        case pid
        case model
        case datasetRelPath = "dataset_rel_path"
        case total
        case pending
        case skipped
        case statusFile = "status_file"
        case message
        case error
        case code
    }
}
