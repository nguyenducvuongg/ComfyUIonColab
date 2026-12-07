import AppKit
import ComfyColabCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator
    let openDashboard: () -> Void

    private var language: AppLanguage {
        orchestrator.settings.language
    }

    var body: some View {
        ZStack {
            LiquidGlassCanvasBackdrop(accentColor: orchestrator.state.accentColor)

            VStack(alignment: .leading, spacing: 12) {
                headerCard
                if shouldShowMetrics {
                    metricsCard
                }
                actionsSection
            }
            .padding(14)
        }
        .frame(width: 330)
        .preferredColorScheme(.dark)
    }

    private var shouldShowMetrics: Bool {
        orchestrator.telemetry != nil ||
            orchestrator.canForceStopRemoteRuntime ||
            orchestrator.computeUsage != nil
    }

    private var headerCard: some View {
        HStack(spacing: 10) {
            ZStack(alignment: .bottomTrailing) {
                BrandAvatarIconView(
                    size: 32,
                    cornerRadius: 8,
                    fallbackTint: orchestrator.state.accentColor
                )

                Circle()
                    .fill(orchestrator.state.accentColor)
                    .frame(width: 9, height: 9)
                    .overlay(
                        Circle()
                            .stroke(LiquidGlassPalette.obsidianBottom, lineWidth: 1.5)
                    )
                    .offset(x: 2, y: 2)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(AppStrings.text(.appName, language: language))
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                Text(orchestrator.state.localizedStatusTitle(language: language))
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(orchestrator.state.accentColor)
                    .lineLimit(1)
            }

            Spacer()

            if let gpuName = orchestrator.telemetry?.gpuName {
                Text(gpuName)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .lineLimit(1)
                    .liquidGlassPill(tint: orchestrator.state.accentColor)
            }
        }
        .padding(12)
        .elevatedCard(cornerRadius: 14, tint: orchestrator.state.accentColor)
    }

    private var metricsCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let limitSeconds = TimeInterval(orchestrator.settings.idleStopMinutes * 60)
            let uptime = controller.readySince.map { max(0, context.date.timeIntervalSince($0)) } ?? 0

            VStack(alignment: .leading, spacing: 8) {
                if let telemetry = orchestrator.telemetry {
                    HStack {
                        Text(AppStrings.text(.telemetryVRAMLabel, language: language))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                        Spacer()
                        Text(
                            "\(LiquidGlassFormatters.formatPercent(telemetry.vramUsageRatio)) · \(LiquidGlassFormatters.formatGB(telemetry.vramUsedBytes))/\(LiquidGlassFormatters.formatGB(telemetry.vramTotalBytes))"
                        )
                        .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(LiquidGlassPalette.textPrimary)
                    }

                    ProgressView(value: telemetry.vramUsageRatio)
                        .tint(
                            telemetry.vramUsageRatio > 0.90
                                ? LiquidGlassPalette.redAccent
                                : LiquidGlassPalette.emeraldAccent
                        )
                        .controlSize(.small)

                    HStack {
                        Text(AppStrings.text(.telemetryQueueLabel, language: language))
                            .font(.system(size: 11.5))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                        Spacer()
                        Text(
                            telemetry.hasActiveQueueWork
                                ? "\(telemetry.queueRunningCount) \(AppStrings.text(.telemetryQueueRunning, language: language)) · \(telemetry.queuePendingCount) \(AppStrings.text(.telemetryQueuePending, language: language))"
                                : AppStrings.text(.telemetryQueueIdle, language: language)
                        )
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(
                            telemetry.hasActiveQueueWork
                                ? LiquidGlassPalette.amberAccent
                                : LiquidGlassPalette.textPrimary
                        )
                    }
                }

                if let usage = orchestrator.computeUsage {
                    HStack {
                        Text(AppStrings.text(.telemetryComputeUnitsLabel, language: language))
                            .font(.system(size: 11.5))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                        Spacer()
                        Text(usage.formattedCompactSummary)
                            .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                            .foregroundStyle(
                                usage.balance < 10.0
                                    ? LiquidGlassPalette.amberAccent
                                    : LiquidGlassPalette.cyanAccent
                            )
                    }
                }

                if orchestrator.telemetry != nil || orchestrator.canForceStopRemoteRuntime {
                    HStack {
                        Text(AppStrings.text(.telemetryIdleLabel, language: language))
                            .font(.system(size: 11.5))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                        Spacer()
                        if orchestrator.settings.idleStopMinutes == 0 {
                            Text(AppStrings.text(.idleWatchdogDisabled, language: language))
                                .font(.system(size: 11.5).monospacedDigit())
                                .foregroundStyle(LiquidGlassPalette.textTertiary)
                        } else {
                            HStack(spacing: 5) {
                                if controller.isIdlePaused {
                                    Text(AppStrings.text(.telemetryPausedBadge, language: language))
                                        .font(.system(size: 9.5, weight: .semibold))
                                        .foregroundStyle(LiquidGlassPalette.orangeAccent)
                                }
                                Text(
                                    "\(LiquidGlassFormatters.formatDuration(controller.idleSecondsObserved)) / \(LiquidGlassFormatters.formatDuration(limitSeconds))"
                                )
                                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                                .foregroundStyle(LiquidGlassPalette.textPrimary)
                            }
                        }
                    }

                    HStack {
                        Text(AppStrings.text(.telemetryUptimeLabel, language: language))
                            .font(.system(size: 11.5))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                        Spacer()
                        Text(LiquidGlassFormatters.formatDuration(uptime, includeHours: true))
                            .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                    }
                }
            }
            .padding(12)
            .elevatedCard(cornerRadius: 14)
        }
    }

    private var actionsSection: some View {
        LiquidGlassContainer(spacing: 8) {
            VStack(spacing: 8) {
                if case .ready = orchestrator.state {
                    Button {
                        controller.openComfyUI()
                    } label: {
                        Label(
                            AppStrings.text(.openComfyUIButton, language: language),
                            systemImage: "arrow.up.forward.app.fill"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.emeraldAccent)
                }

                Button {
                    openDashboard()
                } label: {
                    Label(
                        AppStrings.text(.menuBarOpenDashboardButton, language: language),
                        systemImage: "rectangle.3.group"
                    )
                    .frame(maxWidth: .infinity)
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.indigoAccent)

                if orchestrator.canForceStopRemoteRuntime {
                    Button {
                        Task {
                            await orchestrator.stopSession()
                        }
                    } label: {
                        Label(
                            AppStrings.text(.stopGPUButton, language: language),
                            systemImage: "power"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                }

                Divider()
                    .overlay(LiquidGlassPalette.hairline)

                HStack(spacing: 8) {
                    SettingsLink {
                        Label(
                            AppStrings.text(.menuBarSettingsButton, language: language),
                            systemImage: "gearshape"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.slateAccent)
                    .simultaneousGesture(
                        TapGesture().onEnded {
                            NSApp.activate(ignoringOtherApps: true)
                        }
                    )

                    Button {
                        NSApp.terminate(nil)
                    } label: {
                        Label(
                            AppStrings.text(.menuBarQuitButton, language: language),
                            systemImage: "xmark.circle"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                }
            }
        }
    }
}

#if DEBUG
#Preview("MenuBar Popover") {
    let controller = AppController(
        orchestrator: ColabOrchestrator(
            settings: .default,
            autoOpenBrowserOnReady: false
        )
    )
    return MenuBarView(
        controller: controller,
        orchestrator: controller.orchestrator,
        openDashboard: {}
    )
    .preferredColorScheme(.dark)
}
#endif
