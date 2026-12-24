import Foundation

/// High-level runtime workload mode selected prior to provisioning a Colab GPU.
public enum SessionKind: String, Codable, CaseIterable, Equatable, Hashable, Sendable {
    case comfyUI = "comfyui"
    case loraTraining = "lora_training"
}

/// Supported LoRA training engines on Google Colab.
public enum LoRATrainingEngine: String, Codable, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case aiToolkit = "ai_toolkit"
    case kohyaSS = "kohya_ss"

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .aiToolkit:
            return "Ostris AI-Toolkit"
        case .kohyaSS:
            return "Kohya_ss GUI"
        }
    }
}

/// Target diffusion model family used to auto-recommend the optimal training engine and GPU tier.
public enum LoRAModelFamily: String, Codable, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case flux
    case wanVideo
    case qwenImage
    case sd35AndLtx
    case sdxl
    case ponyIllustrious
    case sd15

    public var id: String { rawValue }

    public var recommendedEngine: LoRATrainingEngine {
        switch self {
        case .flux, .wanVideo, .qwenImage, .sd35AndLtx:
            return .aiToolkit
        case .sdxl, .ponyIllustrious, .sd15:
            return .kohyaSS
        }
    }

    public var recommendedMinimumGPU: GPUType {
        switch self {
        case .wanVideo:
            return .a100
        case .flux, .qwenImage, .sd35AndLtx:
            return .l4
        case .sdxl, .ponyIllustrious, .sd15:
            return .t4
        }
    }

    public func displayName(language: AppLanguage) -> String {
        switch self {
        case .flux:
            return "Flux (Dev / Schnell / Kontext)"
        case .wanVideo:
            return "Wan 2.1 / 2.2 Video"
        case .qwenImage:
            return "Qwen-Image"
        case .sd35AndLtx:
            return "SD 3.5 / LTX Video"
        case .sdxl:
            return "SDXL 1.0"
        case .ponyIllustrious:
            return "Pony / Illustrious"
        case .sd15:
            return language == .vi ? "SD 1.5 (Nhẹ VRAM)" : "SD 1.5 (Lightweight)"
        }
    }

    /// Returns a localized VRAM warning when the chosen GPU is below the model family's recommended tier.
    public func vramWarningIfAny(for gpu: GPUType, language: AppLanguage) -> String? {
        switch self {
        case .wanVideo:
            if gpu == .t4 || gpu == .l4 {
                return language == .vi
                    ? "Wan 2.1/2.2 Video cần nhiều VRAM — khuyên dùng A100/H100 (hoặc giảm rank/resolution trên L4)."
                    : "Wan 2.1/2.2 Video requires high VRAM — A100/H100 is strongly recommended (or quantized/low-rank on L4)."
            }
            return nil
        case .flux, .qwenImage, .sd35AndLtx:
            if gpu == .t4 {
                return language == .vi
                    ? "T4 (16 GB) rất dễ thiếu VRAM khi train \(displayName(language: language)) — nên chọn L4 (24 GB) trở lên."
                    : "T4 (16 GB) is tight for \(displayName(language: language)) training — L4 (24 GB) or higher is recommended."
            }
            return nil
        case .sdxl, .ponyIllustrious, .sd15:
            return nil
        }
    }
}

/// Configuration for a LoRA Training Studio session.
public struct LoRATrainingConfig: Codable, Equatable, Hashable, Sendable {
    public static let defaultDatasetRelativePath = "training/datasets"
    public static let defaultGraceMinutes = 5

    public var modelFamily: LoRAModelFamily
    public var engine: LoRATrainingEngine
    public var datasetRelativePath: String
    public var autoStopOnComplete: Bool
    public var postCompleteGraceMinutes: Int
    public var persistHuggingFaceCache: Bool

    public init(
        modelFamily: LoRAModelFamily = .flux,
        engine: LoRATrainingEngine? = nil,
        datasetRelativePath: String = LoRATrainingConfig.defaultDatasetRelativePath,
        autoStopOnComplete: Bool = true,
        postCompleteGraceMinutes: Int = LoRATrainingConfig.defaultGraceMinutes,
        persistHuggingFaceCache: Bool = true
    ) {
        self.modelFamily = modelFamily
        self.engine = engine ?? modelFamily.recommendedEngine
        let trimmedDataset = datasetRelativePath.trimmingCharacters(in: .whitespacesAndNewlines)
        self.datasetRelativePath = trimmedDataset.isEmpty ? Self.defaultDatasetRelativePath : trimmedDataset
        self.autoStopOnComplete = autoStopOnComplete
        self.postCompleteGraceMinutes = min(60, max(1, postCompleteGraceMinutes))
        self.persistHuggingFaceCache = persistHuggingFaceCache
    }
}

/// Pre-connect session mode selector: ComfyUI inference vs dedicated LoRA Training Studio.
public enum SessionMode: Codable, Equatable, Hashable, Sendable {
    case comfyUI
    case loraTraining(LoRATrainingConfig)

    public static let defaultTraining = SessionMode.loraTraining(LoRATrainingConfig())

    public var kind: SessionKind {
        switch self {
        case .comfyUI:
            return .comfyUI
        case .loraTraining:
            return .loraTraining
        }
    }

    public var isTraining: Bool {
        kind == .loraTraining
    }

    public var trainingConfig: LoRATrainingConfig? {
        switch self {
        case .comfyUI:
            return nil
        case .loraTraining(let config):
            return config
        }
    }
}
