import ComfyColabCore
import SwiftUI

struct ProgressTrackerCard: View {
    let state: AppState
    let stageTimings: [BootStageTiming]
    let totalBootSeconds: TimeInterval?
    let language: AppLanguage

    var body: some View {
        let activeStageIndex = state.macroStageIndex
        let steps: [(Int, String, String)] = [
            (1, AppStrings.text(.stepEnvCheck, language: language), "checkmark.shield"),
            (2, AppStrings.text(.stepProvisioning, language: language), "cpu"),
            (3, AppStrings.text(.stepDriveMount, language: language), "externaldrive"),
            (4, AppStrings.text(.stepComfyBootstrap, language: language), "bolt.fill")
        ]

        FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(AppStrings.text(.progressStepsTitle, language: language))
                        .flxFont(.headline, weight: .semibold)
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer()

                    if case .bootstrapping(let stage, let progress) = state {
                        Text("\(AppStrings.text(stage.stringKey, language: language)) · \(Int((progress * 100).rounded()))%")
                            .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(LiquidGlassPalette.amberAccent)
                    } else if let totalBootSeconds {
                        Text("\(AppStrings.text(.bootTotalDurationLabel, language: language)): \(String(format: "%.1fs", totalBootSeconds))")
                            .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                    }
                }

                HStack(spacing: 10) {
                    ForEach(steps, id: \.0) { index, title, icon in
                        let isCompleted = activeStageIndex > index
                        let isCurrent = activeStageIndex == index
                        let color: Color = isCompleted
                            ? LiquidGlassPalette.emeraldAccent
                            : (isCurrent ? state.accentColor : LiquidGlassPalette.slateAccent)

                        HStack(spacing: 8) {
                            Image(systemName: isCompleted ? "checkmark.circle.fill" : icon)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(color)

                            Text(title)
                                .font(.system(size: 12, weight: isCurrent || isCompleted ? .semibold : .regular))
                                .foregroundStyle(
                                    isCurrent || isCompleted
                                        ? LiquidGlassPalette.textPrimary
                                        : LiquidGlassPalette.textTertiary
                                )
                                .lineLimit(1)

                            Spacer(minLength: 0)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 8)
                        .background(
                            color.opacity(isCurrent ? 0.16 : (isCompleted ? 0.10 : 0.04)),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(color.opacity(isCurrent ? 0.45 : 0.15), lineWidth: 1)
                        )
                    }
                }

                if case .bootstrapping(_, let progress) = state {
                    FLXProgressView(value: progress, variant: .primary)
                }

                if !stageTimings.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 6) {
                            ForEach(stageTimings) { timing in
                                Text("\(timing.stage.rawValue) · \(String(format: "%.1fs", timing.durationSeconds))")
                                    .font(.system(size: 10, weight: .medium, design: .monospaced))
                                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(Color.white.opacity(0.04), in: Capsule(style: .continuous))
                            }
                        }
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: state.accentColor, padding: 16))
    }
}
