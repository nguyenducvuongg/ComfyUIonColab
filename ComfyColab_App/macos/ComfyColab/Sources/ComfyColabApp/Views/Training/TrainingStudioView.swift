import ComfyColabCore
import SwiftUI

/// Prepare-then-confirm surface shown in the Workspace for LoRA training sessions.
struct TrainingStudioView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator
    let language: AppLanguage
    let selectedGPU: GPUType

    private enum StudioMode: Hashable {
        case auto
        case manual
    }

    @State private var mode: StudioMode = .auto

    private var phase: TrainingStudioPhase { orchestrator.trainingStudioPhase }
    private var report: TrainingSetupReport? { phase.setupReport }

    private var trainingConfig: LoRATrainingConfig {
        orchestrator.selectedSessionMode.trainingConfig
            ?? orchestrator.activeSessionMode.trainingConfig
            ?? LoRATrainingConfig()
    }

    var body: some View {
        ScrollView {
            VStack(spacing: 14) {
                headerCard
                content
            }
            .padding(18)
            .frame(maxWidth: 860, alignment: .top)
            .frame(maxWidth: .infinity, alignment: .top)
        }
        .scrollContentBackground(.hidden)
    }

    // MARK: Setup checklist

    private var headerCard: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Image(systemName: "flame.fill")
                        .font(.system(size: 13.5, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.indigoAccent)

                    Text(AppStrings.text(.trainingStudioTitle, language: language))
                        .flxFont(.headline, weight: .semibold)
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                    FLXBadge(trainingConfig.engine.displayName, variant: .primary)

                    Spacer(minLength: 8)

                    idleTimer

                    if !orchestrator.driveFileService.isConnected {
                        FLXButton(
                            AppStrings.text(.trainingStudioSetupDrive, language: language),
                            systemImage: "externaldrive",
                            variant: .secondary
                        ) {
                            controller.selectedSection = .drive
                        }
                    }

                    FLXButton(
                        AppStrings.text(.trainingStudioFreeGPUButton, language: language),
                        systemImage: "stop.circle",
                        variant: .outline
                    ) {
                        Task { await orchestrator.stopSession() }
                    }
                }

                HStack(spacing: 8) {
                    chip(
                        selectedGPU.rawValue.uppercased(),
                        systemImage: "cpu",
                        tint: LiquidGlassPalette.emeraldAccent,
                        isReady: true
                    )
                    chip(
                        AppStrings.text(.trainingStudioSetupDrive, language: language),
                        systemImage: "externaldrive",
                        tint: LiquidGlassPalette.cyanAccent,
                        isReady: orchestrator.driveFileService.isConnected
                    )

                    if let report {
                        chip(
                            String(
                                format: AppStrings.text(.trainingStudioSetupFolders, language: language),
                                report.createdDirectoryCount,
                                report.keptDirectoryCount
                            ),
                            systemImage: "folder.badge.plus",
                            tint: LiquidGlassPalette.emeraldAccent,
                            isReady: true
                        )
                        chip(
                            "\(AppStrings.text(.trainingStudioSetupEnv, language: language)) · \(report.engine.displayName)",
                            systemImage: "shippingbox",
                            tint: LiquidGlassPalette.emeraldAccent,
                            isReady: true
                        )
                        chip(
                            String(
                                format: AppStrings.text(.trainingStudioSetupDatasets, language: language)
                                    + " · "
                                    + AppStrings.text(.trainingStudioDatasetsFound, language: language),
                                report.datasets.count
                            ),
                            systemImage: "photo.stack",
                            tint: LiquidGlassPalette.amberAccent,
                            isReady: true
                        )
                    } else {
                        chip(
                            AppStrings.text(.trainingStudioPreparing, language: language),
                            systemImage: "hourglass",
                            tint: LiquidGlassPalette.amberAccent,
                            isReady: false
                        )
                    }

                    Spacer(minLength: 6)

                    if report != nil {
                        FLXButton(
                            AppStrings.text(.trainingStudioRefreshButton, language: language),
                            systemImage: "arrow.clockwise",
                            variant: .ghost
                        ) {
                            Task { await orchestrator.rescanTrainingSetup() }
                        }
                    }
                }
            }
        }
        .flxCardStyle(
            FLXComfyCardStyle(tint: LiquidGlassPalette.indigoAccent, padding: 16)
        )
    }

    private var idleTimer: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            Group {
                if let enteredAt = orchestrator.trainingStudioEnteredAt {
                    Text(
                        AppStrings.text(.trainingStudioIdleTimer, language: language)
                            + " " + Self.elapsedString(from: enteredAt, to: context.date)
                    )
                } else {
                    Text(AppStrings.text(.trainingStudioIdleTimer, language: language))
                }
            }
            .font(.system(size: 11.5, weight: .medium, design: .monospaced))
            .foregroundStyle(LiquidGlassPalette.textSecondary)
        }
    }

    private func chip(_ title: String, systemImage: String, tint: Color, isReady: Bool) -> some View {
        HStack(spacing: 5) {
            Image(systemName: systemImage)
                .font(.system(size: 10.5, weight: .semibold))
                .foregroundStyle(isReady ? tint : LiquidGlassPalette.textSecondary)
            Image(systemName: isReady ? "checkmark" : "ellipsis")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(isReady ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.textSecondary)
            Text(title)
                .font(.system(size: 11.5, weight: .medium))
                .foregroundStyle(LiquidGlassPalette.textSecondary)
                .lineLimit(1)
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 5)
        .background(Color.white.opacity(0.05), in: Capsule())
        .overlay(Capsule().strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }

    // MARK: Phase content

    @ViewBuilder
    private var content: some View {
        switch phase {
        case .awaitingConfiguration(let report):
            VStack(spacing: 12) {
                Picker("", selection: $mode) {
                    Text(AppStrings.text(.trainingStudioModeAuto, language: language)).tag(StudioMode.auto)
                    Text(AppStrings.text(.trainingStudioModeManual, language: language)).tag(StudioMode.manual)
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                switch mode {
                case .auto:
                    TrainingTemplateGallery(
                        orchestrator: orchestrator,
                        report: report,
                        config: trainingConfig,
                        language: language,
                        launchesDisabled: orchestrator.isAutoCaptionRunning,
                        onLaunch: launch
                    )
                case .manual:
                    TrainingManualForm(
                        orchestrator: orchestrator,
                        report: report,
                        config: trainingConfig,
                        language: language,
                        launchesDisabled: orchestrator.isAutoCaptionRunning,
                        onLaunch: launch
                    )
                }

                TrainingCaptionSection(
                    orchestrator: orchestrator,
                    report: report,
                    config: trainingConfig,
                    language: language
                )
            }
            .id(report)

        case .inactive, .preparing:
            statusCard(message: AppStrings.text(.trainingStudioPreparing, language: language), showsSpinner: true)

        case .launching:
            statusCard(message: AppStrings.text(.trainingStudioLaunching, language: language), showsSpinner: true)

        case .running, .completed, .failed:
            TrainingStudioProgressPane(orchestrator: orchestrator, language: language)
        }
    }

    private func statusCard(message: String, showsSpinner: Bool) -> some View {
        FLXCard {
            HStack(spacing: 10) {
                if showsSpinner {
                    ProgressView()
                        .controlSize(.small)
                }
                Text(message)
                    .font(.system(size: 12.5))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                Spacer(minLength: 0)
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.amberAccent, padding: 14))
    }

    private func launch(_ request: TrainingJobRequest) {
        Task { await orchestrator.startTrainingJob(request) }
    }

    private static func elapsedString(from start: Date, to now: Date) -> String {
        let seconds = max(0, Int(now.timeIntervalSince(start)))
        return String(format: "%02d:%02d", seconds / 60, seconds % 60)
    }
}

/// Progress pane reused while a trainer runs and after it completes or fails.
struct TrainingStudioProgressPane: View {
    @ObservedObject var orchestrator: ColabOrchestrator
    let language: AppLanguage

    private var phase: TrainingStudioPhase { orchestrator.trainingStudioPhase }
    private var status: TrainingStatusSnapshot? { orchestrator.telemetry?.trainingStatus }

    var body: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Text(AppStrings.text(.trainingStudioProgressTitle, language: language))
                        .flxFont(.headline, weight: .semibold)
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer()

                    if let exported = orchestrator.lastCompletedTrainingLora {
                        FLXBadge(exported, variant: .primary)
                    }
                }

                if let status, status.totalSteps > 0 {
                    FLXProgressView(
                        "\(status.currentStep) / \(status.totalSteps)",
                        value: Double(status.currentStep),
                        total: Double(status.totalSteps),
                        variant: .primary
                    )
                } else {
                    FLXProgressView(AppStrings.text(.trainingStudioLaunching, language: language))
                }

                HStack(spacing: 10) {
                    Text(stateLabel)
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                    if let exported = status?.lastExportedLora ?? orchestrator.lastCompletedTrainingLora {
                        Text("\(AppStrings.text(.trainingExportedLoraLabel, language: language)): \(exported)")
                            .font(.system(size: 11.5))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                            .lineLimit(1)
                    }

                    Spacer(minLength: 0)
                }

                if let countdown = orchestrator.trainingCompletionCountdownSeconds {
                    HStack(spacing: 8) {
                        Text(AppStrings.text(.trainingGuardBannerTitle, language: language))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(LiquidGlassPalette.amberAccent)

                        Text("\(countdown)s")
                            .font(.system(size: 11.5, weight: .bold, design: .monospaced))
                            .foregroundStyle(LiquidGlassPalette.amberAccent)

                        Spacer(minLength: 4)

                        FLXButton(
                            AppStrings.text(.trainingCancelAutoStopButton, language: language),
                            variant: .outline
                        ) {
                            orchestrator.cancelTrainingAutoStop()
                        }
                    }
                    .padding(10)
                    .background(LiquidGlassPalette.amberAccent.opacity(0.12), in: RoundedRectangle(cornerRadius: 9, style: .continuous))
                }

                if case .failed(let message) = phase {
                    Text(message)
                        .font(.system(size: 11.5))
                        .foregroundStyle(LiquidGlassPalette.orangeAccent)
                }
            }
        }
        .flxCardStyle(
            FLXComfyCardStyle(
                tint: isCompleted ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.indigoAccent,
                padding: 16
            )
        )
    }

    private var isCompleted: Bool {
        if case .completed = phase { return true }
        return false
    }

    private var stateLabel: String {
        switch phase {
        case .completed:
            return AppStrings.text(.trainingStatusCompleted, language: language)
        case .failed:
            return AppStrings.text(.trainingStudioFailedTitle, language: language)
        case .running, .launching:
            return AppStrings.text(.trainingStudioRunning, language: language)
        default:
            return AppStrings.text(.trainingStatusIdle, language: language)
        }
    }
}
