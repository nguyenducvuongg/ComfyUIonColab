import ComfyColabCore
import SwiftUI

/// Auto tab: pick a built-in template, a dataset folder, then train in one click.
struct TrainingTemplateGallery: View {
    @ObservedObject var orchestrator: ColabOrchestrator
    let report: TrainingSetupReport
    let config: LoRATrainingConfig
    let language: AppLanguage
    let launchesDisabled: Bool
    let onLaunch: (TrainingJobRequest) -> Void

    @State private var selectedTemplateID: String?
    @State private var selectedDataset: String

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
        self._selectedTemplateID = State(initialValue: TrainingTemplatePreset.builtIn.first?.id)
        self._selectedDataset = State(initialValue: TrainingJobDraft(config: config, report: report).datasetPath)
    }

    private var preset: TrainingTemplatePreset? {
        TrainingTemplatePreset.builtIn.first { $0.id == selectedTemplateID }
    }

    private var draft: TrainingJobDraft {
        var draft = TrainingJobDraft(config: config, report: report)
        if let preset {
            draft.apply(preset)
        }
        draft.selectDataset(selectedDataset)
        draft.runName = draft.datasetPath
        return draft
    }

    private var request: TrainingJobRequest? {
        guard let preset else { return nil }
        return draft.request(mode: "template", templateID: preset.id)
    }

    var body: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: 14) {
                LazyVGrid(
                    columns: [
                        GridItem(.flexible(), spacing: 12),
                        GridItem(.flexible(), spacing: 12),
                    ],
                    spacing: 12
                ) {
                    ForEach(TrainingTemplatePreset.builtIn) { item in
                        templateCard(item)
                    }
                }

                TrainingDatasetSection(
                    orchestrator: orchestrator,
                    datasetsRoot: draft.datasetsRoot,
                    datasets: report.datasets,
                    selection: $selectedDataset,
                    language: language
                )

                HStack {
                    Spacer()
                    FLXButton(
                        AppStrings.text(.trainingStudioTrainWithTemplate, language: language),
                        systemImage: "play.fill",
                        variant: .primary
                    ) {
                        if let request {
                            onLaunch(request)
                        }
                    }
                    .disabled(request == nil || launchesDisabled)
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.indigoAccent, padding: 16))
        .onChange(of: report.datasets) { _, nextDatasets in
            if !nextDatasets.contains(where: { $0.path == selectedDataset }) {
                selectedDataset = nextDatasets.first(where: { $0.imageCount > 0 })?.path
                    ?? nextDatasets.first?.path
                    ?? ""
            }
        }
    }

    private func templateCard(_ item: TrainingTemplatePreset) -> some View {
        let isSelected = item.id == selectedTemplateID
        return Button {
            selectedTemplateID = item.id
        } label: {
            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(templateTitle(item))
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)
                    Spacer(minLength: 4)
                    if isSelected {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(LiquidGlassPalette.indigoAccent)
                    }
                }

                Text(templateSubtitle(item))
                    .font(.system(size: 11))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)

                Text("rank \(item.rank) / alpha \(item.alpha)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)

                Text("\(item.steps) steps · LR \(item.learningRate)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                isSelected
                    ? LiquidGlassPalette.indigoAccent.opacity(0.14)
                    : Color.white.opacity(0.04),
                in: RoundedRectangle(cornerRadius: 11, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(
                        isSelected
                            ? LiquidGlassPalette.indigoAccent.opacity(0.55)
                            : Color.white.opacity(0.08),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
    }

    private func templateTitle(_ item: TrainingTemplatePreset) -> String {
        switch item.modelFamily {
        case .krea2:
            return AppStrings.text(.trainingTemplateKreaTitle, language: language)
        default:
            return AppStrings.text(.trainingTemplateFluxTitle, language: language)
        }
    }

    private func templateSubtitle(_ item: TrainingTemplatePreset) -> String {
        switch item.modelFamily {
        case .krea2:
            return AppStrings.text(.trainingTemplateKreaSubtitle, language: language)
        default:
            return AppStrings.text(.trainingTemplateFluxSubtitle, language: language)
        }
    }
}

/// Dataset picker + inline folder creation shared by the Auto and Manual tabs.
struct TrainingDatasetSection: View {
    @ObservedObject var orchestrator: ColabOrchestrator
    let datasetsRoot: String
    let datasets: [TrainingSetupReport.DatasetEntry]
    @Binding var selection: String
    let language: AppLanguage

    @State private var newFolderName = ""
    @State private var errorText: String?
    @State private var isCreatingFolder = false

    private var selectedEntry: TrainingSetupReport.DatasetEntry? {
        datasets.first { $0.path == selection }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 10) {
                Text(AppStrings.text(.trainingStudioDatasetLabel, language: language))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)

                Picker("", selection: $selection) {
                    ForEach(datasets) { entry in
                        Text("\(entry.path) · \(entry.imageCount)").tag(entry.path)
                    }
                    if datasets.isEmpty {
                        Text("—").tag("")
                    }
                }
                .labelsHidden()
                .pickerStyle(.menu)
                .frame(maxWidth: 320, alignment: .leading)

                Spacer(minLength: 0)
            }

            if let selectedEntry {
                Text(
                    String(
                        format: AppStrings.text(.trainingStudioImagesCaptions, language: language),
                        selectedEntry.imageCount,
                        selectedEntry.captionCount
                    )
                )
                .font(.system(size: 11.5))
                .foregroundStyle(LiquidGlassPalette.textSecondary)

                if selectedEntry.isEmpty {
                    Text(AppStrings.text(.trainingStudioEmptyDataset, language: language))
                        .font(.system(size: 11.5))
                        .foregroundStyle(LiquidGlassPalette.amberAccent)
                }
            } else {
                Text(AppStrings.text(.trainingStudioEmptyDataset, language: language))
                    .font(.system(size: 11.5))
                    .foregroundStyle(LiquidGlassPalette.amberAccent)
            }

            HStack(spacing: 8) {
                FLXTextField("\(datasetsRoot)/new_folder", text: $newFolderName)
                    .frame(maxWidth: 320)

                FLXButton(
                    AppStrings.text(.trainingStudioNewFolderButton, language: language),
                    systemImage: "folder.badge.plus",
                    variant: .secondary
                ) {
                    Task { await createFolder() }
                }
                .disabled(isCreatingFolder || newFolderName.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)

                Spacer(minLength: 0)
            }

            if let errorText {
                Text(errorText)
                    .font(.system(size: 11))
                    .foregroundStyle(LiquidGlassPalette.orangeAccent)
            }
        }
    }

    private func createFolder() async {
        let name = newFolderName.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { return }

        isCreatingFolder = true
        errorText = nil
        defer { isCreatingFolder = false }
        do {
            try await orchestrator.driveFileService.createFolder(parentRelPath: datasetsRoot, name: name)
            selection = name
            newFolderName = ""
            await orchestrator.rescanTrainingSetup()
        } catch {
            errorText = error.localizedDescription
        }
    }
}
