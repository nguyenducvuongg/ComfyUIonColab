import ComfyColabCore
import SwiftUI

struct TelemetryStripCard: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator
    let selectedConfig: GPUConfig
    let language: AppLanguage
    let canShowTelemetry: Bool
    let isSessionReady: Bool
    let onTriggerCleanup: () -> Void

    var body: some View {
        telemetryStripBody
    }

    @ViewBuilder
    private var telemetryStripBody: some View {
        let limitSeconds = TimeInterval(orchestrator.settings.idleStopMinutes * 60)
        let idleValue: String = orchestrator.settings.idleStopMinutes == 0
            ? AppStrings.text(.idleWatchdogDisabled, language: language)
            : "\(LiquidGlassFormatters.formatDuration(controller.idleSecondsObserved)) / \(LiquidGlassFormatters.formatDuration(limitSeconds))"

        FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 10) {
                    Label(
                        AppStrings.text(.telemetryTitle, language: language),
                        systemImage: "waveform.path.ecg"
                    )
                    .flxFont(.headline, weight: .semibold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer()

                    if isSessionReady {
                        FLXButton(
                            AppStrings.text(.storageCleanupButton, language: language),
                            systemImage: "sparkles",
                            variant: .outline
                        ) {
                            onTriggerCleanup()
                        }
                        .controlSize(.small)
                        .disabled(orchestrator.isCleaningStorage)
                    }

                    if orchestrator.authStatus.isSignedIn {
                        FLXButton(
                            AppStrings.text(.telemetryRefreshUsageButton, language: language),
                            systemImage: "arrow.clockwise",
                            variant: .outline
                        ) {
                            Task { await orchestrator.refreshComputeUsage() }
                        }
                        .controlSize(.small)
                    }

                    if canShowTelemetry {
                        if let readySince = controller.readySince {
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                let uptime = max(0, context.date.timeIntervalSince(readySince))
                                Text("\(AppStrings.text(.telemetryUptimeLabel, language: language)): \(LiquidGlassFormatters.formatDuration(uptime, includeHours: true))")
                                    .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                            }
                        } else {
                            Text("\(AppStrings.text(.telemetryUptimeLabel, language: language)): \(LiquidGlassFormatters.formatDuration(0, includeHours: true))")
                                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                                .foregroundStyle(LiquidGlassPalette.textSecondary)
                        }
                    }
                }

                if orchestrator.telemetry != nil || orchestrator.authStatus.isSignedIn || orchestrator.computeUsage != nil || orchestrator.storageHealth != nil {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 175), spacing: 10)],
                        spacing: 10
                    ) {
                        if let telemetry = orchestrator.telemetry {
                            telemetryMetricTile(
                                title: AppStrings.text(.telemetryGPULabel, language: language),
                                value: telemetry.gpuName,
                                detail: "\(LiquidGlassFormatters.formatGB(telemetry.vramTotalBytes)) · \(orchestrator.activeSessionName ?? selectedConfig.gpuType.rawValue)",
                                progress: nil
                            )

                            telemetryMetricTile(
                                title: AppStrings.text(.telemetryVRAMLabel, language: language),
                                value: LiquidGlassFormatters.formatPercent(telemetry.vramUsageRatio),
                                detail: "\(LiquidGlassFormatters.formatGB(telemetry.vramUsedBytes)) / \(LiquidGlassFormatters.formatGB(telemetry.vramTotalBytes))",
                                progress: telemetry.vramUsageRatio,
                                progressVariant: telemetry.vramUsageRatio > 0.90 ? .destructive : .primary
                            )

                            telemetryMetricTile(
                                title: AppStrings.text(.telemetryRAMLabel, language: language),
                                value: LiquidGlassFormatters.formatPercent(telemetry.ramUsageRatio),
                                detail: "\(LiquidGlassFormatters.formatGB(telemetry.ramUsedBytes)) / \(LiquidGlassFormatters.formatGB(telemetry.ramTotalBytes))",
                                progress: telemetry.ramUsageRatio,
                                progressVariant: .primary
                            )

                            telemetryMetricTile(
                                title: AppStrings.text(.telemetryQueueLabel, language: language),
                                value: telemetry.hasActiveQueueWork
                                    ? "\(telemetry.queueRunningCount) / \(telemetry.queuePendingCount)"
                                    : AppStrings.text(.telemetryQueueIdle, language: language),
                                detail: "\(AppStrings.text(.telemetryIdleLabel, language: language)): \(idleValue)",
                                progress: nil
                            )
                        }

                        if orchestrator.authStatus.isSignedIn || orchestrator.computeUsage != nil {
                            computeUnitsTile
                        }

                        if let storage = orchestrator.storageHealth {
                            storageHealthTile(storage)
                        }

                        if let training = orchestrator.telemetry?.trainingStatus {
                            trainingStatusTile(training)
                        }
                    }
                }

                if orchestrator.telemetry == nil && canShowTelemetry {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 175), spacing: 10)],
                        spacing: 10
                    ) {
                        ForEach(0..<3, id: \.self) { _ in
                            FLXSkeleton()
                                .frame(height: 54)
                        }
                    }

                    Text(AppStrings.text(.telemetryWaitingData, language: language))
                        .font(.system(size: 12))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.emeraldAccent, padding: 16))
    }

    private func trainingStatusTile(_ training: TrainingStatusSnapshot) -> some View {
        let stateLabel: String = {
            switch training.state {
            case .idle:
                return AppStrings.text(.trainingStatusIdle, language: language)
            case .training:
                return AppStrings.text(.trainingStatusRunning, language: language)
            case .syncing:
                return AppStrings.text(.trainingStatusSyncing, language: language)
            case .completed:
                return AppStrings.text(.trainingStatusCompleted, language: language)
            case .failed:
                return "Failed"
            }
        }()

        var details: [String] = []
        if let job = training.activeJobName, !job.isEmpty {
            details.append(job)
        }
        if training.totalSteps > 0 {
            details.append("\(training.currentStep)/\(training.totalSteps)")
        }
        if let util = training.gpuUtilizationPercent {
            details.append(String(format: "GPU %.0f%%", util))
        }
        if let lora = training.lastExportedLora, !lora.isEmpty {
            details.append("\(AppStrings.text(.trainingExportedLoraLabel, language: language)): \(lora)")
        }

        let valueText: String = {
            if let engine = training.engine {
                return "\(stateLabel) · \(engine.displayName)"
            }
            return stateLabel
        }()

        return telemetryMetricTile(
            title: AppStrings.text(.trainingStatusLabel, language: language),
            value: valueText,
            detail: details.isEmpty ? "127.0.0.1" : details.joined(separator: " · "),
            progress: training.progressRatio,
            progressVariant: training.state == .failed ? .destructive : .primary,
            valueColor: training.state == .completed ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.textPrimary
        )
    }

    private func storageHealthTile(_ storage: StorageHealthSnapshot) -> some View {
        let junkMB = Double(storage.reclaimableJunkBytes) / 1_048_576.0
        let nvmeFree = LiquidGlassFormatters.formatGB(storage.nvmeFreeBytes)
        let driveFree = LiquidGlassFormatters.formatGB(storage.driveFreeBytes)
        let detail = "Drive: \(driveFree) · \(storage.reclaimableJunkCount) junk (\(String(format: "%.1f MB", junkMB)))"

        return telemetryMetricTile(
            title: AppStrings.text(.storageHealthLabel, language: language),
            value: "NVMe \(nvmeFree)",
            detail: detail,
            progress: storage.nvmeTotalBytes > 0 ? storage.nvmeUsedRatio : nil,
            progressVariant: storage.nvmeUsedRatio > 0.90 ? .destructive : .primary
        )
    }

    private var computeUnitsTile: some View {
        let usage = orchestrator.computeUsage
        let isLowBalance = (usage?.balance ?? .infinity) < 10.0
        let valueText = usage.map { LiquidGlassFormatters.formatComputeUnits($0.balance) }
            ?? AppStrings.text(.telemetryUsageUnavailable, language: language)
        let detailText: String = {
            guard let usage else {
                return AppStrings.text(.telemetryBurnRateLabel, language: language)
            }
            var parts = [LiquidGlassFormatters.formatBurnRate(usage.usageRatePerHour)]
            if let est = usage.estimatedHoursRemaining {
                parts.append(String(format: "~%.1fh", est))
            }
            parts.append("\(AppStrings.text(.telemetryAssignmentsLabel, language: language)): \(usage.activeAssignments)")
            return parts.joined(separator: " · ")
        }()

        return telemetryMetricTile(
            title: AppStrings.text(.telemetryComputeUnitsLabel, language: language),
            value: valueText,
            detail: detailText,
            progress: nil,
            valueColor: isLowBalance ? LiquidGlassPalette.amberAccent : LiquidGlassPalette.textPrimary
        )
    }

    func telemetryMetricTile(
        title: String,
        value: String,
        detail: String,
        progress: Double?,
        progressVariant: FLXProgressViewVariant = .primary,
        valueColor: Color = LiquidGlassPalette.textPrimary
    ) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title)
                .font(.system(size: 11, weight: .medium))
                .foregroundStyle(LiquidGlassPalette.textSecondary)

            Text(value)
                .font(.system(size: 15, weight: .bold).monospacedDigit())
                .foregroundStyle(valueColor)
                .lineLimit(1)

            if let progress {
                FLXProgressView(value: progress, variant: progressVariant)
            }

            Text(detail)
                .font(.system(size: 10.5).monospacedDigit())
                .foregroundStyle(LiquidGlassPalette.textTertiary)
                .lineLimit(2)
        }
        .padding(11)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 11, style: .continuous))
    }
}
