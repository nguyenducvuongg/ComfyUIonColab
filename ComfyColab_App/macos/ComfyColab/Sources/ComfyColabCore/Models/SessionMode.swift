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

/// Creative modality of a LoRA target model family.
public enum LoRAModality: String, Codable, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case image
    case video
    case audioMusic = "audio_music"

    public var id: String { rawValue }

    public func displayName(language: AppLanguage) -> String {
        switch self {
        case .image:
            return AppStrings.text(.trainingModalityImage, language: language)
        case .video:
            return AppStrings.text(.trainingModalityVideo, language: language)
        case .audioMusic:
            return AppStrings.text(.trainingModalityMusic, language: language)
        }
    }
}

/// Target diffusion model family used to auto-recommend the optimal training engine, preset, and GPU tier.
public enum LoRAModelFamily: String, Codable, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case krea2
    case flux2
    case flux
    case zImage
    case qwenImage
    case sdxl
    case ponyIllustrious
    case sd15

    case minimaxH3
    case ltx2
    case wanVideo
    case sd35AndLtx

    case aceStep15
    case aceStep15XL
    case musicSongCustom

    public var id: String { rawValue }

    public var modality: LoRAModality {
        switch self {
        case .krea2, .flux2, .flux, .zImage, .qwenImage, .sdxl, .ponyIllustrious, .sd15:
            return .image
        case .minimaxH3, .ltx2, .wanVideo, .sd35AndLtx:
            return .video
        case .aceStep15, .aceStep15XL, .musicSongCustom:
            return .audioMusic
        }
    }

    public static func models(for modality: LoRAModality) -> [LoRAModelFamily] {
        allCases.filter { $0.modality == modality }
    }

    /// Canonical snake_case identifier shared with `comfycolab.training` and `--training-model-family`.
    public var pythonKey: String {
        switch self {
        case .krea2: return "krea2"
        case .flux2: return "flux2"
        case .flux: return "flux"
        case .zImage: return "zimage"
        case .qwenImage: return "qwen_image"
        case .sdxl: return "sdxl"
        case .ponyIllustrious: return "pony_illustrious"
        case .sd15: return "sd15"
        case .minimaxH3: return "minimax_h3"
        case .ltx2: return "ltx2"
        case .wanVideo: return "wan_video"
        case .sd35AndLtx: return "sd35_ltx"
        case .aceStep15: return "ace_step_15"
        case .aceStep15XL: return "ace_step_15_xl"
        case .musicSongCustom: return "music_song_custom"
        }
    }

    public var defaultBaseRepo: String {
        switch self {
        case .krea2: return "krea/Krea-2-Raw"
        case .flux2: return "black-forest-labs/FLUX.2-dev"
        case .flux: return "black-forest-labs/FLUX.1-dev"
        case .zImage: return "Tongyi-MAI/Z-Image"
        case .qwenImage: return "Qwen/Qwen-Image"
        case .sdxl: return "stabilityai/stable-diffusion-xl-base-1.0"
        case .ponyIllustrious: return "AstraliteHeart/pony-diffusion-v6-xl"
        case .sd15: return "runwayml/stable-diffusion-v1-5"
        case .minimaxH3: return "MiniMaxAI/MiniMax-H3"
        case .ltx2: return "Lightricks/LTX-2"
        case .wanVideo: return "Wan-AI/Wan2.1-T2V-14B-Diffusers"
        case .sd35AndLtx: return "stabilityai/stable-diffusion-3.5-large"
        case .aceStep15: return "ACE-Step/Ace-Step1.5"
        case .aceStep15XL: return "ACE-Step/acestep-v15-xl-base"
        case .musicSongCustom: return "ACE-Step/Ace-Step1.5"
        }
    }

    public var recommendedEngine: LoRATrainingEngine {
        switch self {
        case .sdxl, .ponyIllustrious, .sd15:
            return .kohyaSS
        default:
            return .aiToolkit
        }
    }

    public var recommendedMinimumGPU: GPUType {
        switch self {
        case .flux2, .minimaxH3, .ltx2, .wanVideo:
            return .a100
        case .krea2, .flux, .zImage, .qwenImage, .sd35AndLtx, .aceStep15XL, .musicSongCustom:
            return .l4
        case .sdxl, .ponyIllustrious, .sd15, .aceStep15:
            return .t4
        }
    }

    public func displayName(language: AppLanguage) -> String {
        switch self {
        case .krea2:
            return "Krea 2 (Raw → Turbo)"
        case .flux2:
            return "FLUX.2 (Dev / Klein)"
        case .flux:
            return "FLUX.1 (Dev / Schnell / Kontext)"
        case .zImage:
            return "Z-Image (Base / Turbo)"
        case .qwenImage:
            return "Qwen-Image"
        case .sdxl:
            return "SDXL 1.0"
        case .ponyIllustrious:
            return "Pony / Illustrious"
        case .sd15:
            return language == .vi ? "SD 1.5 (Nhẹ VRAM)" : "SD 1.5 (Lightweight)"
        case .minimaxH3:
            return "MiniMax H3 (Video + Audio)"
        case .ltx2:
            return "LTX-2 / LTX-2.3 (Video + Audio)"
        case .wanVideo:
            return "Wan 2.1 / 2.2 Video"
        case .sd35AndLtx:
            return "SD 3.5 / LTX Video"
        case .aceStep15:
            return language == .vi ? "ACE-Step 1.5 (Nhạc / Bài hát — Nhẹ VRAM)" : "ACE-Step 1.5 (Music / Song — Low VRAM)"
        case .aceStep15XL:
            return language == .vi ? "ACE-Step 1.5 XL (4B — Nhạc / Giọng hát)" : "ACE-Step 1.5 XL (4B — Music / Vocals)"
        case .musicSongCustom:
            return language == .vi ? "Tạo Nhạc / Bài Hát Tùy Chỉnh (Audio/Lyrics)" : "Custom Song / Music Model (Audio + Lyrics)"
        }
    }

    /// Returns a localized VRAM warning when the chosen GPU is below the model family's recommended tier.
    public func vramWarningIfAny(for gpu: GPUType, language: AppLanguage) -> String? {
        switch self {
        case .flux2, .minimaxH3, .ltx2, .wanVideo:
            if gpu == .t4 || gpu == .l4 {
                return language == .vi
                    ? "\(displayName(language: language)) cần rất nhiều VRAM — khuyên dùng A100 (40/80GB) hoặc H100 (hoặc bật quantize & giảm resolution/frames trên L4)."
                    : "\(displayName(language: language)) requires high VRAM — A100/H100 is strongly recommended (or use heavy quantization/low-rank on L4)."
            }
            return nil
        case .krea2, .flux, .zImage, .qwenImage, .sd35AndLtx, .aceStep15XL, .musicSongCustom:
            if gpu == .t4 {
                return language == .vi
                    ? "T4 (16 GB) rất dễ thiếu VRAM khi train \(displayName(language: language)) — nên chọn L4 (24 GB) trở lên."
                    : "T4 (16 GB) is tight for \(displayName(language: language)) training — L4 (24 GB) or higher is recommended."
            }
            return nil
        case .sdxl, .ponyIllustrious, .sd15, .aceStep15:
            return nil
        }
    }

    /// Dataset preparation hint shown in SessionModeCard and Optimization UI.
    public func datasetFormatHint(language: AppLanguage) -> String {
        switch self {
        case .krea2:
            return language == .vi
                ? "Train trên krea/Krea-2-Raw (undistilled), sau đó có thể suy luận nhanh với Krea-2-Turbo. Đặt ảnh (.png/.jpg) + file caption .txt cùng tên."
                : "Train on undistilled krea/Krea-2-Raw, then run inference with Krea-2-Turbo. Pair images (.png/.jpg) with matching .txt captions."
        case .minimaxH3:
            return language == .vi
                ? "Video clip MiniMax H3 cần chuẩn 24 FPS và số frame = 17n+5 (vd: 22, 39, 56, 73, 90 frames) kèm tệp .txt mô tả hoặc ảnh tham chiếu."
                : "MiniMax H3 clips work best at 24 FPS with frame count 17n+5 (22, 39, 56, 73, 90 frames) plus matching .txt prompts or reference images."
        case .ltx2, .wanVideo:
            return language == .vi
                ? "Chuẩn bị clip .mp4/.mov ngắn (hoặc ảnh keyframes) cùng tệp caption .txt mô tả chuyển động & góc máy."
                : "Prepare short .mp4/.mov clips (or keyframe images) paired with matching .txt motion & camera captions."
        case .aceStep15, .aceStep15XL, .musicSongCustom:
            return language == .vi
                ? "Đặt tệp nhạc .wav/.mp3/.flac cùng tệp lời/tags .txt hoặc .lrc cùng tên (vd: song01.wav + song01.txt chứa thể loại, tempo, lời hát)."
                : "Place .wav/.mp3/.flac audio files paired with matching .txt or .lrc lyrics/tag files (e.g. song01.wav + song01.txt)."
        default:
            return language == .vi
                ? "Đặt ảnh (.png/.jpg/.webp) và tệp caption .txt cùng tên (vd: img_01.png + img_01.txt) trong thư mục dataset."
                : "Place images (.png/.jpg/.webp) alongside matching .txt caption files (e.g. img_01.png + img_01.txt) inside the dataset folder."
        }
    }
}

/// Summary of auto-generated LoRA training hyperparameters surfaced in UI.
public struct LoRATrainingPresetSummary: Equatable, Sendable {
    public let rank: Int
    public let alpha: Int
    public let learningRate: String
    public let steps: Int
    public let resolutionOrFrames: String
    public let tip: String
}

/// Purpose/goal preset determining network dim/alpha, LR, SNR/noise offset, flip/bucket & dataset advice.
public enum LoRATrainingObjective: String, Codable, CaseIterable, Equatable, Hashable, Sendable, Identifiable {
    case facePortrait = "face_portrait"
    case characterConsistency = "character_consistency"
    case artStyle = "art_style"
    case bodyAnatomy = "body_anatomy"
    case realisticSkinDetail = "realistic_skin_detail"
    case productObject = "product_object"
    case videoMotion = "video_motion"
    case musicVocalStyle = "music_vocal_style"
    case musicGenreInstrument = "music_genre_instrument"

    public var id: String { rawValue }

    public static func compatibleObjectives(for modality: LoRAModality) -> [LoRATrainingObjective] {
        switch modality {
        case .image:
            return [
                .facePortrait,
                .characterConsistency,
                .realisticSkinDetail,
                .bodyAnatomy,
                .artStyle,
                .productObject,
            ]
        case .video:
            return [
                .characterConsistency,
                .facePortrait,
                .bodyAnatomy,
                .realisticSkinDetail,
                .videoMotion,
                .artStyle,
            ]
        case .audioMusic:
            return [
                .musicVocalStyle,
                .musicGenreInstrument,
            ]
        }
    }

    public static func defaultObjective(for modality: LoRAModality) -> LoRATrainingObjective {
        switch modality {
        case .image, .video:
            return .characterConsistency
        case .audioMusic:
            return .musicVocalStyle
        }
    }

    public func displayName(language: AppLanguage) -> String {
        switch self {
        case .facePortrait:
            return language == .vi ? "Khuôn mặt & Biểu cảm (Face / Portrait)" : "Face & Likeness (Portrait)"
        case .characterConsistency:
            return language == .vi ? "Nhân vật đồng nhất (Character / OC)" : "Character Consistency"
        case .artStyle:
            return language == .vi ? "Phong cách & Màu sắc (Style)" : "Visual Style & Aesthetic"
        case .bodyAnatomy:
            return language == .vi ? "Dáng người & Tỷ lệ cơ thể (Body / Pose)" : "Body Proportions & Anatomy"
        case .realisticSkinDetail:
            return language == .vi ? "Chi tiết Da chân thật (Realistic Skin Texture)" : "Realistic Skin & Micro-Detail"
        case .productObject:
            return language == .vi ? "Sản phẩm / Vật thể / Trang phục (Object)" : "Product / Outfit / Object"
        case .videoMotion:
            return language == .vi ? "Chuyển động & Góc máy Video (Motion / Camera)" : "Video Motion & Camera Control"
        case .musicVocalStyle:
            return language == .vi ? "Giọng hát / Ca sĩ (Vocal & Timbre)" : "Vocal Identity & Singing Style"
        case .musicGenreInstrument:
            return language == .vi ? "Thể loại nhạc / Nhạc cụ / Hòa âm (Genre & Mix)" : "Music Genre, Beat & Instrumentation"
        }
    }

    public func subtitle(language: AppLanguage) -> String {
        switch self {
        case .facePortrait:
            return language == .vi
                ? "Ưu tiên giữ đường nét khuôn mặt tự nhiên; tắt lật ngang khi khuôn mặt bất đối xứng."
                : "Preserves facial identity closely; disables horizontal flip for asymmetric features."
        case .characterConsistency:
            return language == .vi
                ? "Cân bằng giữa khuôn mặt, trang phục và đa góc độ toàn thân."
                : "Balances face identity, outfit coherence, and multi-angle framing."
        case .artStyle:
            return language == .vi
                ? "Dim/Alpha rộng hơn với caption dropout giúp học nét vẽ, ánh sáng và bảng màu."
                : "Wider rank/alpha with caption dropout to capture brushwork, lighting, and palette."
        case .bodyAnatomy:
            return language == .vi
                ? "Bật multi-aspect bucket (3:4, 9:16, 1:1) cho ảnh trung cảnh/toàn thân & tư thế."
                : "Enables multi-aspect bucketing (3:4, 9:16, 1:1) for full-body poses and proportions."
        case .realisticSkinDetail:
            return language == .vi
                ? "LR thấp + weighted timestep + high-res crop giúp giữ lỗ chân lông, tàn nhang, tránh da sáp."
                : "Low LR + weighted timesteps + high-res crops preserve pores and avoid plastic/waxy skin."
        case .productObject:
            return language == .vi
                ? "Khóa logo, chất liệu và cấu trúc hình khối; tắt lật ngang giữ chữ/nhãn."
                : "Locks logos, material finish, and geometry with horizontal flip disabled."
        case .videoMotion:
            return language == .vi
                ? "Tối ưu FlowMatch timesteps và rank 16-32 cho chuyển động mượt theo thời gian."
                : "Tunes FlowMatch timesteps and rank 16-32 for smooth temporal dynamics."
        case .musicVocalStyle:
            return language == .vi
                ? "Học âm sắc giọng hát, cách nhả chữ & độ rung; giữ nguyên cặp âm thanh + lời."
                : "Captures vocal timbre, phrasing, and vibrato from clean stem/vocal + lyrics pairs."
        case .musicGenreInstrument:
            return language == .vi
                ? "Học nhịp điệu, nhạc cụ chủ đạo và không gian mix cho bài hát/beat."
                : "Captures instrumentation, rhythm structure, and production mix tags."
        }
    }

    public func recommendedPreset(
        for model: LoRAModelFamily,
        gpu: GPUType,
        language: AppLanguage
    ) -> LoRATrainingPresetSummary {
        let lowVramRes = (gpu == .t4) ? "512 / 768" : "768 / 1024"
        switch self {
        case .facePortrait:
            return LoRATrainingPresetSummary(
                rank: 16,
                alpha: 16,
                learningRate: "1e-4",
                steps: 1000,
                resolutionOrFrames: gpu == .t4 ? "768" : "768 / 1024",
                tip: language == .vi
                    ? "Khuyên dùng 15-25 ảnh cận & bán thân đủ ánh sáng; flip_aug=false."
                    : "Use 15-25 well-lit close-ups & mid-shots; flip_aug=false."
            )
        case .characterConsistency:
            return LoRATrainingPresetSummary(
                rank: 16,
                alpha: 16,
                learningRate: "1e-4",
                steps: 1400,
                resolutionOrFrames: model.modality == .video ? "24fps · 39 frames (17n+5)" : lowVramRes,
                tip: language == .vi
                    ? "Kết hợp 40% cận mặt + 40% nửa người + 20% toàn thân để tránh bị quá khớp một góc."
                    : "Mix 40% close-up + 40% half-body + 20% full-body shots."
            )
        case .artStyle:
            return LoRATrainingPresetSummary(
                rank: 32,
                alpha: 16,
                learningRate: "8e-5",
                steps: 1800,
                resolutionOrFrames: "1024",
                tip: language == .vi
                    ? "Caption chi tiết chủ thể (bỏ qua từ chỉ style) + caption_dropout 0.05."
                    : "Caption subject content accurately while dropping style words (+5% dropout)."
            )
        case .bodyAnatomy:
            return LoRATrainingPresetSummary(
                rank: 24,
                alpha: 16,
                learningRate: "8e-5",
                steps: 1600,
                resolutionOrFrames: gpu == .t4 ? "768 buckets (3:4, 9:16)" : "1024 buckets (3:4, 9:16)",
                tip: language == .vi
                    ? "Bắt buộc bật aspect bucketing để không bị cắt đầu/chân; thêm mô tả tư thế rõ trong .txt."
                    : "Uses multi-aspect bucketing to prevent head/foot cropping; describe pose in .txt."
            )
        case .realisticSkinDetail:
            return LoRATrainingPresetSummary(
                rank: 32,
                alpha: 32,
                learningRate: "5e-5",
                steps: 1800,
                resolutionOrFrames: gpu == .t4 ? "1024 (slow / grad accum)" : "1024 / 1280",
                tip: language == .vi
                    ? "Dùng ảnh RAW sắc nét không filter mịn da, LR thấp 5e-5, noise_offset=0.03, debiased loss."
                    : "Use crisp un-retouched skin photos, low LR 5e-5, noise_offset=0.03, debiased loss."
            )
        case .productObject:
            return LoRATrainingPresetSummary(
                rank: 16,
                alpha: 16,
                learningRate: "1e-4",
                steps: 1200,
                resolutionOrFrames: lowVramRes,
                tip: language == .vi
                    ? "Chụp đa nền & ánh sáng khác nhau; tắt flip_aug để không đảo ngược chữ/logo."
                    : "Vary backgrounds & angles; flip_aug=false to preserve logos and text."
            )
        case .videoMotion:
            return LoRATrainingPresetSummary(
                rank: model == .minimaxH3 ? 16 : 32,
                alpha: 16,
                learningRate: "1e-4",
                steps: 1200,
                resolutionOrFrames: model == .minimaxH3 ? "24fps · 39/56 frames (17n+5)" : "24fps · 49 frames",
                tip: language == .vi
                    ? "Chuẩn hóa clip cùng 24fps, mô tả rõ hướng chuyển động camera/vật thể trong caption."
                    : "Normalize clips to 24fps and clearly describe camera/subject motion in captions."
            )
        case .musicVocalStyle:
            return LoRATrainingPresetSummary(
                rank: 16,
                alpha: 16,
                learningRate: "1e-4",
                steps: 1200,
                resolutionOrFrames: "Audio 44.1/48kHz · 15-45s chunks",
                tip: language == .vi
                    ? "Tách vocal sạch hoặc đoạn ít tạp âm + tệp lời/tags .txt cùng tên."
                    : "Use clean vocal stems or low-noise clips paired with .txt/.lrc lyrics & tags."
            )
        case .musicGenreInstrument:
            return LoRATrainingPresetSummary(
                rank: 32,
                alpha: 16,
                learningRate: "8e-5",
                steps: 1500,
                resolutionOrFrames: "Stereo Audio · 30-90s segments",
                tip: language == .vi
                    ? "Ghi rõ BPM, key nhạc, nhạc cụ & mood vào file .txt để dễ điều khiển prompt sau khi train."
                    : "Tag BPM, musical key, instruments & mood in .txt for strong prompt control."
            )
        }
    }
}

/// Configuration for a LoRA Training Studio session.
public struct LoRATrainingConfig: Codable, Equatable, Hashable, Sendable {
    public static let defaultDatasetRelativePath = "training/datasets"
    public static let defaultGraceMinutes = 5

    public var modelFamily: LoRAModelFamily
    public var engine: LoRATrainingEngine
    public var objective: LoRATrainingObjective
    public var triggerWord: String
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
        persistHuggingFaceCache: Bool = true,
        objective: LoRATrainingObjective? = nil,
        triggerWord: String = ""
    ) {
        self.modelFamily = modelFamily
        self.engine = engine ?? modelFamily.recommendedEngine
        let chosenObjective = objective ?? LoRATrainingObjective.defaultObjective(for: modelFamily.modality)
        let allowed = LoRATrainingObjective.compatibleObjectives(for: modelFamily.modality)
        self.objective = allowed.contains(chosenObjective)
            ? chosenObjective
            : LoRATrainingObjective.defaultObjective(for: modelFamily.modality)
        self.triggerWord = triggerWord.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedDataset = datasetRelativePath.trimmingCharacters(in: .whitespacesAndNewlines)
        self.datasetRelativePath = trimmedDataset.isEmpty ? Self.defaultDatasetRelativePath : trimmedDataset
        self.autoStopOnComplete = autoStopOnComplete
        self.postCompleteGraceMinutes = min(60, max(1, postCompleteGraceMinutes))
        self.persistHuggingFaceCache = persistHuggingFaceCache
    }

    private enum CodingKeys: String, CodingKey {
        case modelFamily
        case engine
        case objective
        case triggerWord
        case datasetRelativePath
        case autoStopOnComplete
        case postCompleteGraceMinutes
        case persistHuggingFaceCache
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        let family = try container.decodeIfPresent(LoRAModelFamily.self, forKey: .modelFamily) ?? .flux
        let decodedEngine = try container.decodeIfPresent(LoRATrainingEngine.self, forKey: .engine)
        let decodedObjective = try container.decodeIfPresent(LoRATrainingObjective.self, forKey: .objective)
        let decodedTrigger = try container.decodeIfPresent(String.self, forKey: .triggerWord) ?? ""
        let decodedDataset = try container.decodeIfPresent(String.self, forKey: .datasetRelativePath)
            ?? Self.defaultDatasetRelativePath
        let decodedAutoStop = try container.decodeIfPresent(Bool.self, forKey: .autoStopOnComplete) ?? true
        let decodedGrace = try container.decodeIfPresent(Int.self, forKey: .postCompleteGraceMinutes)
            ?? Self.defaultGraceMinutes
        let decodedHFCache = try container.decodeIfPresent(Bool.self, forKey: .persistHuggingFaceCache) ?? true

        self.init(
            modelFamily: family,
            engine: decodedEngine,
            datasetRelativePath: decodedDataset,
            autoStopOnComplete: decodedAutoStop,
            postCompleteGraceMinutes: decodedGrace,
            persistHuggingFaceCache: decodedHFCache,
            objective: decodedObjective,
            triggerWord: decodedTrigger
        )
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
