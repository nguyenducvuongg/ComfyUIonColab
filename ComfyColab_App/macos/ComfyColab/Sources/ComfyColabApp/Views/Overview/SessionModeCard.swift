import ComfyColabCore
import SwiftUI

struct SessionModeCard: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator
    let selectedGPU: GPUType
    let language: AppLanguage
    let isSessionBusy: Bool

    @State private var cachedTrainingConfig = LoRATrainingConfig()

    private var activeTrainingConfig: LoRATrainingConfig {
        orchestrator.selectedSessionMode.trainingConfig ?? cachedTrainingConfig
    }

    var body: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Label(
                        AppStrings.text(.sessionModeLabel, language: language),
                        systemImage: "slider.horizontal.3"
                    )
                    .flxFont(.headline, weight: .semibold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer()

                    if case .loraTraining(let config) = orchestrator.selectedSessionMode {
                        FLXBadge(config.engine.displayName, variant: .primary)
                    } else {
                        FLXBadge(AppStrings.text(.sessionModeComfyTitle, language: language), variant: .secondary)
                    }
                }

                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 10),
                        GridItem(.flexible(), spacing: 10)
                    ],
                    spacing: 10
                ) {
                    modeOptionButton(
                        title: AppStrings.text(.sessionModeComfyTitle, language: language),
                        subtitle: AppStrings.text(.sessionModeComfySubtitle, language: language),
                        systemImage: "photo.stack.fill",
                        tint: LiquidGlassPalette.cyanAccent,
                        isSelected: !orchestrator.selectedSessionMode.isTraining
                    ) {
                        orchestrator.selectedSessionMode = .comfyUI
                    }

                    modeOptionButton(
                        title: AppStrings.text(.sessionModeTrainingTitle, language: language),
                        subtitle: AppStrings.text(.sessionModeTrainingSubtitle, language: language),
                        systemImage: "flame.fill",
                        tint: LiquidGlassPalette.indigoAccent,
                        isSelected: orchestrator.selectedSessionMode.isTraining
                    ) {
                        orchestrator.selectedSessionMode = .loraTraining(cachedTrainingConfig)
                    }
                }
                .disabled(isSessionBusy)

                if case .loraTraining(let trainingConfig) = orchestrator.selectedSessionMode {
                    trainingConfigSection(trainingConfig)
                        .disabled(isSessionBusy)
                }
            }
        }
        .flxCardStyle(
            FLXComfyCardStyle(
                tint: orchestrator.selectedSessionMode.isTraining
                    ? LiquidGlassPalette.indigoAccent
                    : LiquidGlassPalette.cyanAccent,
                padding: 16
            )
        )
        .onChange(of: orchestrator.selectedSessionMode) { _, nextMode in
            if case .loraTraining(let cfg) = nextMode {
                cachedTrainingConfig = cfg
            }
        }
    }

    private func modeOptionButton(
        title: String,
        subtitle: String,
        systemImage: String,
        tint: Color,
        isSelected: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 7) {
                    Image(systemName: systemImage)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(isSelected ? tint : LiquidGlassPalette.textSecondary)

                    Text(title)
                        .font(.system(size: 13.5, weight: .bold))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer()

                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(tint)
                    }
                }

                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected ? tint.opacity(0.14) : Color.white.opacity(0.04),
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(isSelected ? tint.opacity(0.55) : Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    @ViewBuilder
    private func trainingConfigSection(_ config: LoRATrainingConfig) -> some View {
        let compatibleObjectives = LoRATrainingObjective.compatibleObjectives(for: config.modelFamily.modality)
        let presetSummary = config.objective.recommendedPreset(
            for: config.modelFamily,
            gpu: selectedGPU,
            language: language
        )

        VStack(alignment: .leading, spacing: 10) {
            Divider().overlay(LiquidGlassPalette.borderSubtle)

            Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
                GridRow {
                    Text(AppStrings.text(.trainingModelFamilyLabel, language: language))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)

                    Picker(
                        AppStrings.text(.trainingModelFamilyLabel, language: language),
                        selection: Binding(
                            get: { config.modelFamily },
                            set: { nextFamily in
                                var updated = config
                                updated.modelFamily = nextFamily
                                updated.engine = nextFamily.recommendedEngine
                                let allowed = LoRATrainingObjective.compatibleObjectives(for: nextFamily.modality)
                                if !allowed.contains(updated.objective) {
                                    updated.objective = LoRATrainingObjective.defaultObjective(for: nextFamily.modality)
                                }
                                cachedTrainingConfig = updated
                                orchestrator.selectedSessionMode = .loraTraining(updated)
                            }
                        )
                    ) {
                        Section(LoRAModality.image.displayName(language: language)) {
                            ForEach(LoRAModelFamily.models(for: .image)) { family in
                                Text(family.displayName(language: language)).tag(family)
                            }
                        }
                        Section(LoRAModality.video.displayName(language: language)) {
                            ForEach(LoRAModelFamily.models(for: .video)) { family in
                                Text(family.displayName(language: language)).tag(family)
                            }
                        }
                        Section(LoRAModality.audioMusic.displayName(language: language)) {
                            ForEach(LoRAModelFamily.models(for: .audioMusic)) { family in
                                Text(family.displayName(language: language)).tag(family)
                            }
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: 320, alignment: .leading)
                }

                GridRow {
                    Text(AppStrings.text(.trainingObjectiveLabel, language: language))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)

                    Picker(
                        AppStrings.text(.trainingObjectiveLabel, language: language),
                        selection: Binding(
                            get: {
                                compatibleObjectives.contains(config.objective)
                                    ? config.objective
                                    : LoRATrainingObjective.defaultObjective(for: config.modelFamily.modality)
                            },
                            set: { nextObjective in
                                var updated = config
                                updated.objective = nextObjective
                                cachedTrainingConfig = updated
                                orchestrator.selectedSessionMode = .loraTraining(updated)
                            }
                        )
                    ) {
                        ForEach(compatibleObjectives) { objective in
                            Text(objective.displayName(language: language)).tag(objective)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: 320, alignment: .leading)
                }

                GridRow {
                    HStack(spacing: 6) {
                        Text(AppStrings.text(.trainingEngineLabel, language: language))
                            .font(.system(size: 12, weight: .medium))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)

                        FLXBadge(
                            "\(AppStrings.text(.trainingEngineRecommendedBadge, language: language)): \(config.modelFamily.recommendedEngine.displayName)",
                            variant: .secondary
                        )
                    }

                    Picker(
                        AppStrings.text(.trainingEngineLabel, language: language),
                        selection: Binding(
                            get: { config.engine },
                            set: { nextEngine in
                                var updated = config
                                updated.engine = nextEngine
                                cachedTrainingConfig = updated
                                orchestrator.selectedSessionMode = .loraTraining(updated)
                            }
                        )
                    ) {
                        Text("AI-Toolkit").tag(LoRATrainingEngine.aiToolkit)
                        Text("Kohya_ss").tag(LoRATrainingEngine.kohyaSS)
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(maxWidth: 320, alignment: .leading)
                }

                GridRow {
                    Text(AppStrings.text(.trainingTriggerWordLabel, language: language))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)

                    FLXTextField(
                        AppStrings.text(.trainingTriggerWordPlaceholder, language: language),
                        text: Binding(
                            get: { config.triggerWord },
                            set: { nextTrigger in
                                var updated = config
                                updated.triggerWord = nextTrigger
                                cachedTrainingConfig = updated
                                orchestrator.selectedSessionMode = .loraTraining(updated)
                            }
                        )
                    )
                    .frame(maxWidth: 320, alignment: .leading)
                }

                GridRow {
                    Text(AppStrings.text(.trainingDatasetPathLabel, language: language))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)

                    HStack(spacing: 8) {
                        Text(config.datasetRelativePath)
                            .font(.system(size: 11.5, design: .monospaced))
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                            .lineLimit(1)
                            .truncationMode(.middle)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 5)
                            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 7, style: .continuous))

                        FLXButton(
                            AppStrings.text(.navDrive, language: language),
                            systemImage: "externaldrive.connected.to.line.below",
                            variant: .outline
                        ) {
                            controller.selectedSection = .drive
                        }
                        .controlSize(.small)
                    }
                }
            }

            VStack(alignment: .leading, spacing: 5) {
                HStack(spacing: 6) {
                    Image(systemName: "wand.and.stars")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.cyanAccent)
                    Text("\(AppStrings.text(.trainingPresetPreviewLabel, language: language)): \(config.modelFamily.defaultBaseRepo)")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)
                    Spacer()
                    FLXBadge("Rank \(presetSummary.rank)/\(presetSummary.alpha)", variant: .secondary)
                    FLXBadge("LR \(presetSummary.learningRate)", variant: .secondary)
                    FLXBadge("\(presetSummary.steps) steps", variant: .secondary)
                }

                Text(config.objective.subtitle(language: language))
                    .font(.system(size: 11))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)

                Text("\(presetSummary.resolutionOrFrames) · \(presetSummary.tip)")
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(LiquidGlassPalette.cyanAccent)

                Text(config.modelFamily.datasetFormatHint(language: language))
                    .font(.system(size: 10.5))
                    .foregroundStyle(LiquidGlassPalette.textTertiary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 9, style: .continuous))

            if let warning = config.modelFamily.vramWarningIfAny(for: selectedGPU, language: language) {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12))
                        .foregroundStyle(LiquidGlassPalette.amberAccent)
                    Text(warning)
                        .font(.system(size: 11.5))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(9)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LiquidGlassPalette.amberAccent.opacity(0.11),
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                )
            }

            HStack(spacing: 16) {
                Toggle(
                    AppStrings.text(.trainingAutoStopToggle, language: language),
                    isOn: Binding(
                        get: { config.autoStopOnComplete },
                        set: { enabled in
                            var updated = config
                            updated.autoStopOnComplete = enabled
                            cachedTrainingConfig = updated
                            orchestrator.selectedSessionMode = .loraTraining(updated)
                        }
                    )
                )
                .toggleStyle(.switch)
                .font(.system(size: 12))

                if config.autoStopOnComplete {
                    Picker(
                        "",
                        selection: Binding(
                            get: { config.postCompleteGraceMinutes },
                            set: { minutes in
                                var updated = config
                                updated.postCompleteGraceMinutes = minutes
                                cachedTrainingConfig = updated
                                orchestrator.selectedSessionMode = .loraTraining(updated)
                            }
                        )
                    ) {
                        Text("1m").tag(1)
                        Text("3m").tag(3)
                        Text("5m").tag(5)
                        Text("10m").tag(10)
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(width: 72)
                }
            }

            Toggle(
                AppStrings.text(.trainingPersistHFCacheToggle, language: language),
                isOn: Binding(
                    get: { config.persistHuggingFaceCache },
                    set: { enabled in
                        var updated = config
                        updated.persistHuggingFaceCache = enabled
                        cachedTrainingConfig = updated
                        orchestrator.selectedSessionMode = .loraTraining(updated)
                    }
                )
            )
            .toggleStyle(.switch)
            .font(.system(size: 12))
        }
        .padding(.top, 2)
    }
}
