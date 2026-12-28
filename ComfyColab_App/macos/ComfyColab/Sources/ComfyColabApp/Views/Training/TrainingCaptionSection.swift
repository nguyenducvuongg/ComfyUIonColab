import ComfyColabCore
import SwiftUI

/// Auto-caption card shown while the studio waits for configuration.
/// Generates `<stem>.txt` beside every image so the trainer has usable captions.
struct TrainingCaptionSection: View {
    @ObservedObject var orchestrator: ColabOrchestrator
    let report: TrainingSetupReport
    let config: LoRATrainingConfig
    let language: AppLanguage

    @State private var datasetPath: String
    @State private var model: CaptionModel = .florence2
    @State private var triggerWord: String
    @State private var overwrite = false

    init(
        orchestrator: ColabOrchestrator,
        report: TrainingSetupReport,
        config: LoRATrainingConfig,
        language: AppLanguage
    ) {
        self.orchestrator = orchestrator
        self.report = report
        self.config = config
        self.language = language
        let draft = TrainingJobDraft(config: config, report: report)
        self._datasetPath = State(initialValue: draft.datasetPath)
        self._triggerWord = State(initialValue: config.triggerWord)
    }

    private var datasetsRoot: String {
        TrainingJobDraft(config: config, report: report).datasetsRoot
    }

    private var captionStatus: CaptionStatusSnapshot? {
        orchestrator.telemetry?.captionStatus
    }

    private var isRunning: Bool {
        orchestrator.isAutoCaptionRunning
    }

    private var isTriggerMissing: Bool {
        model == .trigger && triggerWord.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    private var canStart: Bool {
        !datasetPath.isEmpty && !isRunning && !isTriggerMissing
    }

    private var request: AutoCaptionRequest {
        AutoCaptionRequest(
            datasetRelPath: "\(datasetsRoot)/\(datasetPath)",
            triggerWord: triggerWord.trimmingCharacters(in: .whitespacesAndNewlines),
            model: model,
            overwrite: overwrite
        )
    }

    var body: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "text.bubble")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.cyanAccent)

                    Text(AppStrings.text(.trainingCaptionTitle, language: language))
                        .flxFont(.headline, weight: .semibold)
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer(minLength: 8)

                    if isRunning {
                        ProgressView()
                            .controlSize(.small)
                    }
                }

                Text(AppStrings.text(.trainingCaptionSubtitle, language: language))
                    .font(.system(size: 11.5))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)

                TrainingDatasetSection(
                    orchestrator: orchestrator,
                    datasetsRoot: datasetsRoot,
                    datasets: report.datasets,
                    selection: $datasetPath,
                    language: language
                )

                HStack(spacing: 14) {
                    Text(AppStrings.text(.trainingCaptionModelLabel, language: language))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)

                    Picker("", selection: $model) {
                        ForEach(CaptionModel.allCases, id: \.self) { option in
                            Text(option.displayName(language: language)).tag(option)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: 220, alignment: .leading)

                    FLXTextField(
                        AppStrings.text(.trainingTriggerWordPlaceholder, language: language),
                        text: $triggerWord
                    )
                    .frame(maxWidth: 240)

                    FLXToggle(
                        AppStrings.text(.trainingCaptionOverwriteToggle, language: language),
                        isOn: $overwrite
                    )
                }

                if let status = captionStatus, status.state == .running, status.total > 0 {
                    FLXProgressView(
                        String(
                            format: AppStrings.text(.trainingCaptionProgressFormat, language: language),
                            status.done,
                            status.total,
                            status.current ?? "…"
                        ),
                        value: Double(status.done),
                        total: Double(status.total),
                        variant: .primary
                    )
                }

                if isTriggerMissing {
                    Text(AppStrings.text(.trainingCaptionTriggerHint, language: language))
                        .font(.system(size: 11.5))
                        .foregroundStyle(LiquidGlassPalette.amberAccent)
                }

                if let error = orchestrator.autoCaptionError {
                    Text(error)
                        .font(.system(size: 11.5))
                        .foregroundStyle(LiquidGlassPalette.orangeAccent)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if let notice = orchestrator.autoCaptionNotice {
                    Text(notice)
                        .font(.system(size: 11.5))
                        .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                        .fixedSize(horizontal: false, vertical: true)
                }

                HStack(spacing: 10) {
                    Spacer(minLength: 0)

                    FLXButton(
                        AppStrings.text(.trainingCaptionStartButton, language: language),
                        systemImage: "wand.and.stars",
                        variant: .secondary
                    ) {
                        Task { await orchestrator.startAutoCaption(request) }
                    }
                    .disabled(!canStart)
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.cyanAccent, padding: 16))
        .onChange(of: report.datasets) { _, nextDatasets in
            if !nextDatasets.contains(where: { $0.path == datasetPath }) {
                datasetPath = nextDatasets.first(where: { $0.imageCount > 0 })?.path
                    ?? nextDatasets.first?.path
                    ?? ""
            }
        }
    }
}
