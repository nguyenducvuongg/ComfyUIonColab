import ComfyColabCore
import SwiftUI

/// Manual tab: full parameter form; `Confirm & Train` stays disabled until the draft validates.
struct TrainingManualForm: View {
    @ObservedObject var orchestrator: ColabOrchestrator
    let report: TrainingSetupReport
    let config: LoRATrainingConfig
    let language: AppLanguage
    let launchesDisabled: Bool
    let onLaunch: (TrainingJobRequest) -> Void

    @State private var draft: TrainingJobDraft

    init(
        orchestrator: ColabOrchestrator,
        report: TrainingSetupReport,
        config: LoRATrainingConfig,
        language: AppLanguage,
        launchesDisabled: Bool = false,
        onLaunch: @escaping (TrainingJobRequest) -> Void
    ) {
        self.orchestrator = orchestrator
        self.report = report
        self.config = config
        self.language = language
        self.launchesDisabled = launchesDisabled
        self.onLaunch = onLaunch
        self._draft = State(initialValue: TrainingJobDraft(config: config, report: report))
    }

    private var compatibleObjectives: [LoRATrainingObjective] {
        LoRATrainingObjective.compatibleObjectives(for: draft.modelFamily.modality)
    }

    private var validationMessage: String? {
        switch draft.validation {
        case .valid:
            return nil
        case .invalid(.emptyDataset):
            return AppStrings.text(.trainingStudioEmptyDataset, language: language)
        case .invalid:
            return AppStrings.text(.trainingStudioInvalidForm, language: language)
        }
    }

    var body: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: 10) {
                    GridRow {
                        fieldLabel(AppStrings.text(.trainingModelFamilyLabel, language: language))
                        Picker(
                            AppStrings.text(.trainingModelFamilyLabel, language: language),
                            selection: familyBinding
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
                        fieldLabel(AppStrings.text(.trainingObjectiveLabel, language: language))
                        Picker(
                            AppStrings.text(.trainingObjectiveLabel, language: language),
                            selection: $draft.objective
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
                        fieldLabel(AppStrings.text(.trainingEngineLabel, language: language))
                        Picker(
                            AppStrings.text(.trainingEngineLabel, language: language),
                            selection: $draft.engine
                        ) {
                            ForEach(LoRATrainingEngine.allCases) { engine in
                                Text(engine.displayName).tag(engine)
                            }
                        }
                        .labelsHidden()
                        .pickerStyle(.menu)
                        .frame(maxWidth: 320, alignment: .leading)
                    }

                    GridRow {
                        fieldLabel(AppStrings.text(.trainingStudioRunNameLabel, language: language))
                        FLXTextField("portrait_v1", text: $draft.runName)
                            .frame(maxWidth: 320)
                    }

                    GridRow {
                        fieldLabel(AppStrings.text(.trainingTriggerWordLabel, language: language))
                        FLXTextField(
                            AppStrings.text(.trainingTriggerWordPlaceholder, language: language),
                            text: $draft.triggerWord
                        )
                        .frame(maxWidth: 320)
                    }

                    GridRow {
                        fieldLabel(AppStrings.text(.trainingStudioRankLabel, language: language))
                        HStack(spacing: 10) {
                            FLXTextField("32", text: intBinding(\.rank))
                                .frame(width: 90)
                            fieldLabel(AppStrings.text(.trainingStudioAlphaLabel, language: language))
                            FLXTextField("16", text: intBinding(\.alpha))
                                .frame(width: 90)
                        }
                    }

                    GridRow {
                        fieldLabel(AppStrings.text(.trainingStudioLearningRateLabel, language: language))
                        FLXTextField("1e-4", text: $draft.learningRate)
                            .frame(maxWidth: 140)
                    }

                    GridRow {
                        fieldLabel(AppStrings.text(.trainingStudioStepsLabel, language: language))
                        FLXTextField("1200", text: intBinding(\.steps))
                            .frame(width: 120)
                    }

                    GridRow {
                        fieldLabel(AppStrings.text(.trainingStudioResolutionLabel, language: language))
                        FLXTextField("1024", text: $draft.resolutionOrFrames)
                            .frame(maxWidth: 220)
                    }

                    GridRow {
                        fieldLabel(AppStrings.text(.trainingStudioGraceLabel, language: language))
                        FLXTextField("5", text: intBinding(\.postCompleteGraceMinutes))
                            .frame(width: 90)
                    }
                }

                Divider().overlay(LiquidGlassPalette.borderSubtle)

                TrainingDatasetSection(
                    orchestrator: orchestrator,
                    datasetsRoot: draft.datasetsRoot,
                    datasets: report.datasets,
                    selection: $draft.datasetPath,
                    language: language
                )

                Divider().overlay(LiquidGlassPalette.borderSubtle)

                FLXToggle(
                    AppStrings.text(.trainingAutoStopToggle, language: language),
                    isOn: $draft.autoStopOnComplete
                )

                FLXToggle(
                    AppStrings.text(.trainingPersistHFCacheToggle, language: language),
                    isOn: $draft.persistHuggingFaceCache
                )

                HStack(spacing: 10) {
                    if let validationMessage {
                        Text(validationMessage)
                            .font(.system(size: 11.5))
                            .foregroundStyle(LiquidGlassPalette.amberAccent)
                    }

                    Spacer(minLength: 0)

                    FLXButton(
                        AppStrings.text(.trainingStudioConfirmAndTrain, language: language),
                        systemImage: "play.fill",
                        variant: .primary
                    ) {
                        if let request = draft.request(mode: "manual") {
                            onLaunch(request)
                        }
                    }
                    .disabled(draft.request(mode: "manual") == nil || launchesDisabled)
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.indigoAccent, padding: 16))
        .onChange(of: report) { _, newReport in
            draft.updateReport(newReport)
        }
    }

    private var familyBinding: Binding<LoRAModelFamily> {
        Binding(
            get: { draft.modelFamily },
            set: { nextFamily in
                let previousModality = draft.modelFamily.modality
                draft.modelFamily = nextFamily
                draft.engine = nextFamily.recommendedEngine
                let allowed = LoRATrainingObjective.compatibleObjectives(for: nextFamily.modality)
                if !allowed.contains(draft.objective) {
                    draft.objective = LoRATrainingObjective.defaultObjective(for: nextFamily.modality)
                }
                if nextFamily.modality != previousModality {
                    let trimmedRes = draft.resolutionOrFrames.trimmingCharacters(in: .whitespacesAndNewlines)
                    let defaults: Set<String> = [
                        TrainingJobDraft.defaultResolutionOrFrames(for: .image),
                        TrainingJobDraft.defaultResolutionOrFrames(for: .video),
                        TrainingJobDraft.defaultResolutionOrFrames(for: .audioMusic),
                    ]
                    if trimmedRes.isEmpty || defaults.contains(trimmedRes) {
                        draft.resolutionOrFrames = TrainingJobDraft.defaultResolutionOrFrames(for: nextFamily.modality)
                    }
                }
            }
        )
    }

    private func intBinding(_ keyPath: WritableKeyPath<TrainingJobDraft, Int>) -> Binding<String> {
        Binding(
            get: { String(draft[keyPath: keyPath]) },
            set: { raw in
                draft[keyPath: keyPath] = Int(raw.filter(\.isNumber)) ?? 0
            }
        )
    }

    private func fieldLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(LiquidGlassPalette.textSecondary)
    }
}
