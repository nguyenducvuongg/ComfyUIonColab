import Foundation

/// Google Drive and local VM NVMe storage health snapshot returned by `comfycolab doctor --storage`.
public struct StorageHealthSnapshot: Equatable, Codable, Sendable {
    public let driveFreeBytes: Int64
    public let driveTotalBytes: Int64
    public let nvmeFreeBytes: Int64
    public let nvmeTotalBytes: Int64
    public let reclaimableJunkCount: Int
    public let reclaimableJunkBytes: Int64
    public let fetchedAt: Date

    private enum CodingKeys: String, CodingKey {
        case driveFreeBytes = "drive_free_bytes"
        case driveTotalBytes = "drive_total_bytes"
        case nvmeFreeBytes = "nvme_free_bytes"
        case nvmeTotalBytes = "nvme_total_bytes"
        case reclaimableJunkCount = "reclaimable_junk_count"
        case reclaimableJunkBytes = "reclaimable_junk_bytes"
        case fetchedAt = "fetched_at"
    }

    public init(
        driveFreeBytes: Int64,
        driveTotalBytes: Int64,
        nvmeFreeBytes: Int64,
        nvmeTotalBytes: Int64,
        reclaimableJunkCount: Int,
        reclaimableJunkBytes: Int64,
        fetchedAt: Date = Date()
    ) {
        self.driveFreeBytes = max(0, driveFreeBytes)
        self.driveTotalBytes = max(0, driveTotalBytes)
        self.nvmeFreeBytes = max(0, nvmeFreeBytes)
        self.nvmeTotalBytes = max(0, nvmeTotalBytes)
        self.reclaimableJunkCount = max(0, reclaimableJunkCount)
        self.reclaimableJunkBytes = max(0, reclaimableJunkBytes)
        self.fetchedAt = fetchedAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.driveFreeBytes = max(0, try container.decodeIfPresent(Int64.self, forKey: .driveFreeBytes) ?? 0)
        self.driveTotalBytes = max(0, try container.decodeIfPresent(Int64.self, forKey: .driveTotalBytes) ?? 0)
        self.nvmeFreeBytes = max(0, try container.decodeIfPresent(Int64.self, forKey: .nvmeFreeBytes) ?? 0)
        self.nvmeTotalBytes = max(0, try container.decodeIfPresent(Int64.self, forKey: .nvmeTotalBytes) ?? 0)
        self.reclaimableJunkCount = max(0, try container.decodeIfPresent(Int.self, forKey: .reclaimableJunkCount) ?? 0)
        self.reclaimableJunkBytes = max(0, try container.decodeIfPresent(Int64.self, forKey: .reclaimableJunkBytes) ?? 0)
        self.fetchedAt = try container.decodeIfPresent(Date.self, forKey: .fetchedAt) ?? Date()
    }

    public var driveUsedRatio: Double {
        guard driveTotalBytes > 0 else { return 0 }
        let used = max(0, driveTotalBytes - driveFreeBytes)
        return min(1.0, Double(used) / Double(driveTotalBytes))
    }

    public var nvmeUsedRatio: Double {
        guard nvmeTotalBytes > 0 else { return 0 }
        let used = max(0, nvmeTotalBytes - nvmeFreeBytes)
        return min(1.0, Double(used) / Double(nvmeTotalBytes))
    }
}

/// Result returned by `comfycolab cleanup`.
public struct StorageCleanupResult: Equatable, Codable, Sendable {
    public let dryRun: Bool
    public let removedCount: Int
    public let freedBytes: Int64
    public let samplePaths: [String]

    private enum CodingKeys: String, CodingKey {
        case dryRun = "dry_run"
        case removedCount = "removed_count"
        case freedBytes = "freed_bytes"
        case samplePaths = "sample_paths"
    }

    public init(
        dryRun: Bool,
        removedCount: Int,
        freedBytes: Int64,
        samplePaths: [String] = []
    ) {
        self.dryRun = dryRun
        self.removedCount = max(0, removedCount)
        self.freedBytes = max(0, freedBytes)
        self.samplePaths = samplePaths
    }
}

/// Visual severity for surfaced optimization hints.
public enum OptimizationHintSeverity: String, Equatable, Sendable {
    case info
    case tip
    case warning
}

/// One-click optimization action executed directly from the Overview dashboard.
public enum OptimizationQuickAction: Equatable, Sendable {
    case applyBootProfile(BootProfile)
    case applyVRAMPreset(VRAMOptimizationPreset)
    case enableIdleWatchdog(minutes: Int)
    case switchGPUType(GPUType)
    case runStorageCleanup
}

/// Actionable optimization recommendation displayed to the user in `OptimizationAdvisorCard`.
public struct OptimizationHint: Equatable, Identifiable, Sendable {
    public let id: String
    public let severity: OptimizationHintSeverity
    public let title: String
    public let detail: String
    public let actionLabel: String?
    public let action: OptimizationQuickAction?

    public init(
        id: String,
        severity: OptimizationHintSeverity,
        title: String,
        detail: String,
        actionLabel: String? = nil,
        action: OptimizationQuickAction? = nil
    ) {
        self.id = id
        self.severity = severity
        self.title = title
        self.detail = detail
        self.actionLabel = actionLabel
        self.action = action
    }
}

/// Computes up to 3 prioritized, actionable optimization hints from hardware, cost, boot timings, and telemetry.
public enum OptimizationAdvisor {
    public static func evaluate(
        gpu: GPUConfig,
        settings: AppSettings,
        computeUsage: ColabComputeUsage?,
        telemetry: TelemetrySnapshot?,
        storage: StorageHealthSnapshot?,
        bootTimings: [BootStageTiming],
        isSessionReady: Bool,
        sessionMode: SessionMode = .comfyUI,
        language: AppLanguage
    ) -> [OptimizationHint] {
        var candidates: [(priority: Int, hint: OptimizationHint)] = []
        let estRate = gpu.gpuType.estimatedComputeUnitsPerHour(highMem: gpu.highMem)

        if case .loraTraining(let trainingCfg) = sessionMode {
            if let vramWarning = trainingCfg.modelFamily.vramWarningIfAny(for: gpu.gpuType, language: language) {
                let minGPU = trainingCfg.modelFamily.recommendedMinimumGPU
                candidates.append((
                    98,
                    OptimizationHint(
                        id: "lora-vram-warning",
                        severity: .warning,
                        title: language == .vi
                            ? "VRAM có thể thiếu cho \(trainingCfg.modelFamily.displayName(language: language))"
                            : "VRAM may be tight for \(trainingCfg.modelFamily.displayName(language: language))",
                        detail: vramWarning,
                        actionLabel: gpu.gpuType != minGPU
                            ? (language == .vi ? "Chọn \(minGPU.rawValue)" : "Use \(minGPU.rawValue)")
                            : nil,
                        action: gpu.gpuType != minGPU ? .switchGPUType(minGPU) : nil
                    )
                ))
            }
            if !trainingCfg.autoStopOnComplete && (gpu.gpuType == .a100 || gpu.gpuType == .h100) {
                candidates.append((
                    92,
                    OptimizationHint(
                        id: "lora-autostop-off",
                        severity: .warning,
                        title: language == .vi
                            ? "Chưa bật tự dừng GPU sau khi train xong"
                            : "Auto-Stop after training is disabled",
                        detail: language == .vi
                            ? "Nên bật tự dừng để tránh tiêu tốn ~\(String(format: "%.2f", estRate)) CU/giờ sau khi xuất LoRA xong."
                            : "Enable Auto-Stop on Complete to avoid burning ~\(String(format: "%.2f", estRate)) CU/hr once LoRA export finishes."
                    )
                ))
            }
        }

        if let usage = computeUsage, usage.balance < 10.0 {
            let formattedRate = String(format: "%.2f", estRate)
            let formattedBalance = String(format: "%.2f", usage.balance)
            candidates.append((
                100,
                OptimizationHint(
                    id: "low-cu-balance",
                    severity: .warning,
                    title: language == .vi ? "Số dư Compute Units thấp (\(formattedBalance) CU)" : "Low Compute Units balance (\(formattedBalance) CU)",
                    detail: language == .vi
                        ? "\(gpu.gpuType.rawValue) tiêu thụ ước tính ~\(formattedRate) CU/giờ. Cân nhắc chuyển sang T4 hoặc bật tự dừng GPU."
                        : "\(gpu.gpuType.rawValue) burns ~\(formattedRate) CU/hr. Consider switching to T4 or tightening Idle Auto-Stop.",
                    actionLabel: gpu.gpuType != .t4
                        ? (language == .vi ? "Dùng T4" : "Switch to T4")
                        : nil,
                    action: gpu.gpuType != .t4 ? .switchGPUType(.t4) : nil
                )
            ))
        }

        if settings.idleStopMinutes == 0 && (gpu.gpuType == .a100 || gpu.gpuType == .h100) {
            candidates.append((
                95,
                OptimizationHint(
                    id: "high-burn-watchdog-off",
                    severity: .warning,
                    title: language == .vi ? "Tự dừng khi rảnh đang tắt trên \(gpu.gpuType.rawValue)" : "Idle Auto-Stop is off on \(gpu.gpuType.rawValue)",
                    detail: language == .vi
                        ? "GPU cao cấp đốt nhiều Compute Units mỗi giờ; nên đặt tự dừng sau 15 phút rảnh."
                        : "High-tier GPUs consume Compute Units rapidly; enabling a 15-minute idle watchdog prevents forgotten charges.",
                    actionLabel: language == .vi ? "Bật 15 phút" : "Set 15 min",
                    action: .enableIdleWatchdog(minutes: 15)
                )
            ))
        }

        if let telemetry, telemetry.vramUsageRatio >= 0.90, settings.vramPreset != .lowVRAM {
            let pct = Int((telemetry.vramUsageRatio * 100).rounded())
            candidates.append((
                90,
                OptimizationHint(
                    id: "high-vram-pressure",
                    severity: .warning,
                    title: language == .vi ? "VRAM đang căng (\(pct)%)" : "High VRAM pressure (\(pct)%)",
                    detail: language == .vi
                        ? "Bật chế độ Low VRAM (--lowvram) cho phiên kế tiếp để giảm lỗi Out-of-Memory."
                        : "Switch to the Low VRAM (--lowvram) preset for the next boot to reduce Out-of-Memory errors.",
                    actionLabel: language == .vi ? "Đặt Low VRAM" : "Use Low VRAM",
                    action: .applyVRAMPreset(.lowVRAM)
                )
            ))
        }

        if let storage, isSessionReady,
           (storage.reclaimableJunkBytes >= 50 * 1024 * 1024 || storage.reclaimableJunkCount >= 5 || storage.nvmeFreeBytes < 5 * 1024 * 1024 * 1024) {
            let mb = Double(storage.reclaimableJunkBytes) / 1_048_576.0
            candidates.append((
                80,
                OptimizationHint(
                    id: "storage-cleanup",
                    severity: storage.nvmeFreeBytes < 5 * 1024 * 1024 * 1024 ? .warning : .tip,
                    title: language == .vi
                        ? String(format: "Có thể giải phóng %.1f MB rác & cache", mb)
                        : String(format: "%.1f MB of junk & cache reclaimable", mb),
                    detail: language == .vi
                        ? "Dọn tệp tạm .tmp, lỗi tên %20 và cache pip cũ mà không đụng models/workflows."
                        : "Safely removes .tmp files, %20 duplicates, and old pip caches without touching models or workflows.",
                    actionLabel: language == .vi ? "Dọn rác ngay" : "Clean Up",
                    action: .runStorageCleanup
                )
            ))
        }

        let slowCustomNodes = bootTimings.first(where: { $0.stage == .CUSTOM_NODES })?.durationSeconds ?? 0
        if (slowCustomNodes >= 45 || (gpu.gpuType == .t4 && settings.installVideoNodes)) && settings.bootProfile != .fast {
            candidates.append((
                70,
                OptimizationHint(
                    id: "fast-boot-profile",
                    severity: .tip,
                    title: language == .vi ? "Tăng tốc khởi động với hồ sơ Siêu tốc" : "Speed up startup with Fast Boot profile",
                    detail: language == .vi
                        ? "Tắt kiểm tra cập nhật nodes và bộ video nodes nặng khi bạn chỉ cần vào ComfyUI ngay."
                        : "Skips node git updates and heavy video nodes to reach ComfyUI in seconds from backup.",
                    actionLabel: language == .vi ? "Chọn Siêu tốc" : "Use Fast Boot",
                    action: .applyBootProfile(.fast)
                )
            ))
        }

        if candidates.isEmpty {
            let resolvedFlags = settings.vramPreset.resolvedComfyArgs(for: gpu.gpuType).joined(separator: " ")
            let flagSummary = resolvedFlags.isEmpty ? (language == .vi ? "Thủ công" : "Manual") : resolvedFlags
            candidates.append((
                10,
                OptimizationHint(
                    id: "optimal-baseline",
                    severity: .info,
                    title: language == .vi ? "Cấu hình tối ưu cho \(gpu.gpuType.rawValue)" : "Balanced configuration for \(gpu.gpuType.rawValue)",
                    detail: language == .vi
                        ? "Ước tính ~\(String(format: "%.2f", estRate)) CU/giờ · Cờ VRAM: \(flagSummary)\(gpu.gpuType.supportsSageAttention && settings.enableSageAttention ? " + SageAttention" : "")."
                        : "Est. ~\(String(format: "%.2f", estRate)) CU/hr · VRAM flags: \(flagSummary)\(gpu.gpuType.supportsSageAttention && settings.enableSageAttention ? " + SageAttention" : "")."
                )
            ))
        }

        return candidates
            .sorted { $0.priority > $1.priority }
            .prefix(3)
            .map(\.hint)
    }
}
