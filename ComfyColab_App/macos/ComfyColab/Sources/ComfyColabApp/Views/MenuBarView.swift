import AppKit
import ComfyColabCore
import SwiftUI

struct MenuBarView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator
    @ObservedObject var updateService: AppUpdateService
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
        .frame(width: 356)
        .preferredColorScheme(.dark)
    }

    private var shouldShowMetrics: Bool {
        orchestrator.telemetry != nil ||
            orchestrator.canForceStopRemoteRuntime ||
            orchestrator.computeUsage != nil
    }

    private var headerCard: some View {
        FLXCard {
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
                        .flxFont(.headline, weight: .bold)
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Text(orchestrator.state.localizedStatusTitle(language: language))
                        .flxFont(.caption, weight: .medium)
                        .foregroundStyle(orchestrator.state.accentColor)
                        .lineLimit(1)
                }

                Spacer()

                if let gpuName = orchestrator.telemetry?.gpuName {
                    FLXBadge(gpuName, variant: .secondary)
                        .lineLimit(1)
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: orchestrator.state.accentColor, padding: 12))
    }

    private var metricsCard: some View {
        let limitSeconds = TimeInterval(orchestrator.settings.idleStopMinutes * 60)

        return FLXCard {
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

                    FLXProgressView(
                        value: telemetry.vramUsageRatio,
                        variant: telemetry.vramUsageRatio > 0.90 ? .destructive : .primary
                    )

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
                                    FLXBadge(AppStrings.text(.telemetryPausedBadge, language: language), variant: .secondary)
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
                        if let readySince = controller.readySince {
                            TimelineView(.periodic(from: .now, by: 1)) { context in
                                let uptime = max(0, context.date.timeIntervalSince(readySince))
                                Text(LiquidGlassFormatters.formatDuration(uptime, includeHours: true))
                                    .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                            }
                        } else {
                            Text(LiquidGlassFormatters.formatDuration(0, includeHours: true))
                                .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                                .foregroundStyle(LiquidGlassPalette.textPrimary)
                        }
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 12, spacing: 8))
    }

    private var actionsSection: some View {
        LiquidGlassContainer(spacing: 8) {
            VStack(spacing: 8) {
                if case .ready = orchestrator.state {
                    FLXButton(variant: .primary) {
                        controller.openComfyUI()
                    } label: {
                        Label(
                            AppStrings.text(.openComfyUIButton, language: language),
                            systemImage: "arrow.up.forward.app.fill"
                        )
                        .frame(maxWidth: .infinity)
                    }
                }

                FLXButton(variant: .secondary) {
                    openDashboard()
                } label: {
                    Label(
                        AppStrings.text(.menuBarOpenDashboardButton, language: language),
                        systemImage: "rectangle.3.group"
                    )
                    .frame(maxWidth: .infinity)
                }

                if let release = updateService.availableRelease {
                    FLXButton(variant: .outline) {
                        openDashboard()
                        controller.openUpdateChecker(triggerCheck: false)
                    } label: {
                        Label(
                            "\(AppStrings.text(.updateBadgeShort, language: language)) v\(release.version.description)",
                            systemImage: "arrow.down.circle.fill"
                        )
                        .frame(maxWidth: .infinity)
                    }
                }

                if orchestrator.canForceStopRemoteRuntime {
                    FLXButton(role: .destructive, variant: .outline) {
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
                }

                if orchestrator.canForceStopRemoteRuntime ||
                    !orchestrator.existingSessions.isEmpty ||
                    (orchestrator.computeUsage?.activeAssignments ?? 0) > 0 {
                    FLXButton(role: .destructive, variant: .outline) {
                        Task {
                            await orchestrator.stopAllSessions()
                        }
                    } label: {
                        Label(
                            AppStrings.text(.stopAllSessionsButton, language: language),
                            systemImage: "trash.circle.fill"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .disabled(orchestrator.isStoppingAllSessions)
                } else if orchestrator.authStatus.isSignedIn && !orchestrator.state.isActiveSession {
                    FLXButton(variant: .outline) {
                        Task {
                            await orchestrator.verifyNoActiveSessions()
                        }
                    } label: {
                        Label(
                            AppStrings.text(.verifySessionsStoppedButton, language: language),
                            systemImage: "checkmark.shield"
                        )
                        .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
                    .disabled(orchestrator.isStoppingAllSessions)
                }

                Divider()
                    .overlay(LiquidGlassPalette.hairline)

                HStack(spacing: 8) {
                    SettingsLink {
                        Label(
                            AppStrings.text(.menuBarSettingsButton, language: language),
                            systemImage: "gearshape"
                        )
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                    }
                    .buttonStyle(FLXButtonStyle(variant: .outline))
                    .controlSize(.small)
                    .simultaneousGesture(
                        TapGesture().onEnded {
                            NSApp.activate(ignoringOtherApps: true)
                        }
                    )

                    FLXButton(role: .destructive, variant: .outline) {
                        NSApp.terminate(nil)
                    } label: {
                        Label(
                            AppStrings.text(.menuBarQuitButton, language: language),
                            systemImage: "xmark.circle"
                        )
                        .lineLimit(1)
                        .frame(maxWidth: .infinity)
                    }
                    .controlSize(.small)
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
        updateService: controller.updateService,
        openDashboard: {}
    )
    .flxTheme(.comfyColab)
    .preferredColorScheme(.dark)
}
#endif
