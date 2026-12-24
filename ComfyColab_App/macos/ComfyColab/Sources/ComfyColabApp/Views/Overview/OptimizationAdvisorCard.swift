import ComfyColabCore
import SwiftUI

extension BootProfile {
    func title(language: AppLanguage) -> String {
        switch self {
        case .fast:
            return AppStrings.text(.bootProfileFast, language: language)
        case .balanced:
            return AppStrings.text(.bootProfileBalanced, language: language)
        case .full:
            return AppStrings.text(.bootProfileFull, language: language)
        case .custom:
            return AppStrings.text(.bootProfileCustom, language: language)
        }
    }
}

extension VRAMOptimizationPreset {
    func title(language: AppLanguage) -> String {
        switch self {
        case .auto:
            return AppStrings.text(.vramPresetAuto, language: language)
        case .lowVRAM:
            return AppStrings.text(.vramPresetLow, language: language)
        case .normalVRAM:
            return AppStrings.text(.vramPresetNormal, language: language)
        case .highVRAM:
            return AppStrings.text(.vramPresetHigh, language: language)
        case .manual:
            return AppStrings.text(.vramPresetManual, language: language)
        }
    }
}

struct OptimizationAdvisorCard: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator
    @Binding var selectedConfig: GPUConfig
    let language: AppLanguage
    let isSessionBusy: Bool
    let isSessionReady: Bool
    let onTriggerCleanup: () -> Void

    var body: some View {
        let hints = OptimizationAdvisor.evaluate(
            gpu: selectedConfig,
            settings: orchestrator.settings,
            computeUsage: orchestrator.computeUsage,
            telemetry: orchestrator.telemetry,
            storage: orchestrator.storageHealth,
            bootTimings: orchestrator.bootStageTimings,
            isSessionReady: isSessionReady,
            sessionMode: isSessionReady ? orchestrator.activeSessionMode : orchestrator.selectedSessionMode,
            language: language
        )

        FLXCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    Label(
                        AppStrings.text(.optimizationAdvisorTitle, language: language),
                        systemImage: "sparkles.rectangle.stack"
                    )
                    .flxFont(.headline, weight: .semibold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer()

                    let estCU = selectedConfig.gpuType.estimatedComputeUnitsPerHour(highMem: selectedConfig.highMem)
                    FLXBadge(String(format: "~%.2f CU/h", estCU), variant: .secondary)
                        .monospacedDigit()
                }

                VStack(spacing: 8) {
                    ForEach(hints) { hint in
                        hintRow(for: hint)
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.cyanAccent, padding: 16))
    }

    private func hintRow(for hint: OptimizationHint) -> some View {
        let tint: Color = {
            switch hint.severity {
            case .warning:
                return LiquidGlassPalette.amberAccent
            case .tip:
                return LiquidGlassPalette.cyanAccent
            case .info:
                return LiquidGlassPalette.emeraldAccent
            }
        }()

        let iconName: String = {
            switch hint.severity {
            case .warning:
                return "exclamationmark.triangle.fill"
            case .tip:
                return "bolt.badge.checkmark.fill"
            case .info:
                return "checkmark.seal.fill"
            }
        }()

        return HStack(alignment: .center, spacing: 10) {
            Image(systemName: iconName)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)

            VStack(alignment: .leading, spacing: 2) {
                Text(hint.title)
                    .font(.system(size: 12.5, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                Text(hint.detail)
                    .font(.system(size: 11))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            if let label = hint.actionLabel, let action = hint.action {
                FLXButton(label, variant: .outline) {
                    handleAction(action)
                }
                .controlSize(.small)
                .disabled(isActionDisabled(action))
            }
        }
        .padding(10)
        .background(tint.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .strokeBorder(tint.opacity(0.24), lineWidth: 1)
        )
    }

    private func isActionDisabled(_ action: OptimizationQuickAction) -> Bool {
        switch action {
        case .switchGPUType, .applyBootProfile, .applyVRAMPreset:
            return isSessionBusy
        case .enableIdleWatchdog:
            return false
        case .runStorageCleanup:
            return !isSessionReady || orchestrator.isCleaningStorage
        }
    }

    private func handleAction(_ action: OptimizationQuickAction) {
        switch action {
        case .switchGPUType(let gpu):
            selectedConfig.gpuType = gpu
        case .runStorageCleanup:
            onTriggerCleanup()
        default:
            orchestrator.applyOptimizationAction(action) { updated in
                controller.persistSettings(updated)
            }
        }
    }
}
