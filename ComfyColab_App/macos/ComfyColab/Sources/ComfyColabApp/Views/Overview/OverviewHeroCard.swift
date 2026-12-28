import ComfyColabCore
import SwiftUI

struct OverviewHeroCard: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator
    @Binding var selectedConfig: GPUConfig
    let language: AppLanguage
    let isPreFlightReady: Bool
    let isSessionBusy: Bool
    let isStoppingAllSessions: Bool
    let reportHasColabBinary: Bool
    let onShowModelDownloader: () -> Void
    let onShowPhoneVCamQR: () -> Void
    let onConfirmStopAll: () -> Void

    var body: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 16) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 8) {
                            Image(systemName: orchestrator.state.symbolName)
                                .font(.system(size: 13, weight: .semibold))
                                .foregroundStyle(orchestrator.state.accentColor)

                            Text(orchestrator.state.localizedStatusTitle(language: language))
                                .font(.system(size: 12, weight: .semibold))
                                .foregroundStyle(orchestrator.state.accentColor)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 3)
                                .liquidGlassPill(tint: orchestrator.state.accentColor)

                            if let sessionName = orchestrator.activeSessionName {
                                FLXBadge(sessionName, variant: .secondary)
                            }

                            let shownMode = (orchestrator.state.isActiveSession || orchestrator.state == .preFlight || orchestrator.state == .stopping)
                                ? orchestrator.activeSessionMode
                                : orchestrator.selectedSessionMode
                            FLXBadge(
                                shownMode.trainingConfig?.engine.displayName ?? "ComfyUI",
                                variant: shownMode.isTraining ? .primary : .secondary
                            )

                            if let port = orchestrator.activeLocalPort {
                                FLXBadge(":\(port)", variant: .secondary)
                                    .monospacedDigit()
                            }
                        }

                        Text(AppStrings.text(.appSubtitle, language: language))
                            .flxFont(.title2, weight: .bold)
                            .foregroundStyle(LiquidGlassPalette.textPrimary)

                        heroSubtitleView
                    }

                    Spacer(minLength: 16)

                    heroPrimaryActionColumn
                }

                if !isPreFlightReady {
                    HStack(spacing: 10) {
                        Image(systemName: "wrench.and.screwdriver.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(LiquidGlassPalette.amberAccent)

                        Text(AppStrings.text(.preFlightMissingAction, language: language))
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(LiquidGlassPalette.textPrimary)

                        Spacer()

                        FLXButton(AppStrings.text(.navAccount, language: language), variant: .outline) {
                            controller.selectedSection = .account
                        }
                        .controlSize(.small)
                    }
                    .padding(11)
                    .background(
                        LiquidGlassPalette.amberAccent.opacity(0.10),
                        in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                    )
                } else if !orchestrator.authStatus.isSignedIn, case .idle = orchestrator.state {
                    HStack(spacing: 10) {
                        Image(systemName: "person.badge.key.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(LiquidGlassPalette.amberAccent)

                        Text(AppStrings.text(.accountNotSignedInHint, language: language))
                            .font(.system(size: 12))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)

                        Spacer()

                        FLXButton(AppStrings.text(.accountSignInButton, language: language), variant: .outline) {
                            if reportHasColabBinary {
                                Task { await orchestrator.signInToColab() }
                            } else {
                                controller.selectedSection = .account
                            }
                        }
                        .controlSize(.small)
                        .disabled(orchestrator.isSigningIn)
                    }
                    .padding(11)
                    .background(
                        LiquidGlassPalette.indigoAccent.opacity(0.10),
                        in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                    )
                }

                if let countdownSeconds = orchestrator.trainingCompletionCountdownSeconds {
                    HStack(spacing: 10) {
                        Image(systemName: "timer")
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(LiquidGlassPalette.amberAccent)

                        Text("\(AppStrings.text(.trainingGuardBannerTitle, language: language)) \(countdownSeconds)s")
                            .font(.system(size: 12.5, weight: .semibold).monospacedDigit())
                            .foregroundStyle(LiquidGlassPalette.textPrimary)

                        Spacer()

                        FLXButton(
                            AppStrings.text(.trainingCancelAutoStopButton, language: language),
                            variant: .outline
                        ) {
                            orchestrator.cancelTrainingAutoStop()
                        }
                        .controlSize(.small)
                    }
                    .padding(11)
                    .background(
                        LiquidGlassPalette.amberAccent.opacity(0.12),
                        in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                    )
                }

                if case .error(.gpuUnavailable(let failedGPU, _)) = orchestrator.state {
                    HStack(spacing: 10) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .font(.system(size: 13))
                            .foregroundStyle(LiquidGlassPalette.amberAccent)

                        Text(AppStrings.text(.gpuUnavailableRecoveryHint, language: language))
                            .font(.system(size: 12))
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)

                        Spacer(minLength: 8)

                        FLXButton(
                            AppStrings.text(.gpuCleanAndRetryButton, language: language),
                            systemImage: "arrow.clockwise.circle",
                            variant: .outline
                        ) {
                            Task {
                                await orchestrator.cleanupOrphanedSessionsAndRetry(
                                    gpu: selectedConfig,
                                    mode: orchestrator.selectedSessionMode
                                )
                            }
                        }
                        .controlSize(.small)
                        .disabled(isSessionBusy || isStoppingAllSessions || orchestrator.isSigningIn)

                        if let fallback = failedGPU.fallbackGPU {
                            FLXButton(
                                String(
                                    format: AppStrings.text(.gpuFallbackButtonFormat, language: language),
                                    fallback.rawValue
                                ),
                                systemImage: "arrow.down.circle",
                                variant: .secondary
                            ) {
                                selectedConfig.gpuType = fallback
                                if !fallback.supportsHighMem {
                                    selectedConfig.highMem = false
                                }
                                Task {
                                    await orchestrator.startSession(
                                        gpu: selectedConfig,
                                        mode: orchestrator.selectedSessionMode
                                    )
                                }
                            }
                            .controlSize(.small)
                            .disabled(!isPreFlightReady || isSessionBusy || isStoppingAllSessions || orchestrator.isSigningIn)
                        }
                    }
                    .padding(11)
                    .background(
                        LiquidGlassPalette.amberAccent.opacity(0.10),
                        in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                    )
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: orchestrator.state.accentColor, padding: 20, spacing: 14))
    }

    @ViewBuilder
    private var heroSubtitleView: some View {
        switch orchestrator.state {
        case .error(let appError):
            Text(appError.localizedMessage(language: language))
                .font(.system(size: 12.5, weight: .medium))
                .foregroundStyle(LiquidGlassPalette.redAccent)
                .fixedSize(horizontal: false, vertical: true)

        case .ready(let localURL):
            Text("\(AppStrings.text(.localEndpointLabel, language: language)): \(localURL.absoluteString)")
                .font(.system(size: 12.5, design: .monospaced))
                .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                .textSelection(.enabled)

        default:
            Text(
                "\(AppStrings.text(.gpuTypeLabel, language: language)): \(selectedConfig.gpuType.displayName)\(selectedConfig.effectiveHighMem ? " · High-RAM" : "")"
            )
            .font(.system(size: 12.5))
            .foregroundStyle(LiquidGlassPalette.textSecondary)
        }
    }

    private var heroPrimaryActionColumn: some View {
        VStack(alignment: .trailing, spacing: 8) {
            switch orchestrator.state {
            case .ready:
                HStack(spacing: 8) {
                    FLXButton(
                        AppStrings.text(.openComfyUIButton, language: language),
                        systemImage: "arrow.up.forward.app.fill",
                        variant: .primary
                    ) {
                        controller.openComfyUI()
                    }

                    if !orchestrator.activeSessionMode.isTraining {
                        FLXButton(
                            AppStrings.text(.downloaderButton, language: language),
                            systemImage: "arrow.down.to.line.compact",
                            variant: .secondary
                        ) {
                            onShowModelDownloader()
                        }

                        if orchestrator.tailscaleURL != nil {
                            FLXButton(
                                AppStrings.text(.phoneVCamButton, language: language),
                                systemImage: "qrcode",
                                variant: .secondary
                            ) {
                                onShowPhoneVCamQR()
                            }
                        }
                    }
                }

                FLXButton(
                    AppStrings.text(.stopGPUButton, language: language),
                    systemImage: "stop.circle.fill",
                    role: .destructive,
                    variant: .outline
                ) {
                    Task { await orchestrator.stopSession() }
                }

                if orchestrator.existingSessions.count > 1 || (orchestrator.computeUsage?.activeAssignments ?? 0) > 1 {
                    FLXButton(
                        AppStrings.text(.stopAllSessionsButton, language: language),
                        systemImage: "trash.circle.fill",
                        role: .destructive,
                        variant: .outline
                    ) {
                        onConfirmStopAll()
                    }
                    .controlSize(.small)
                    .disabled(isStoppingAllSessions)
                }

            case .preFlight, .waitingForColabAuth, .provisioning, .waitingForDriveAuth, .bootstrapping, .reconnecting:
                FLXButton(
                    AppStrings.text(
                        orchestrator.canForceStopRemoteRuntime ? .forceStopButton : .stopGPUButton,
                        language: language
                    ),
                    systemImage: "stop.circle.fill",
                    role: .destructive,
                    variant: .outline
                ) {
                    Task { await orchestrator.stopSession() }
                }

            case .stopping:
                HStack(spacing: 6) {
                    FLXProgressView().controlSize(.small)
                    Text(AppStrings.text(.statusStopping, language: language))
                        .font(.system(size: 12.5, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .liquidGlassPill(tint: LiquidGlassPalette.slateAccent)

            case .idle, .error:
                let actionKey: AppStringKey = {
                    if case .error = orchestrator.state { return .retryButton }
                    return orchestrator.selectedSessionMode.isTraining ? .startTrainingButton : .startGPUButton
                }()

                FLXButton(
                    AppStrings.text(actionKey, language: language),
                    systemImage: "play.fill",
                    variant: .primary
                ) {
                    Task { await orchestrator.startSession(gpu: selectedConfig, mode: orchestrator.selectedSessionMode) }
                }
                .disabled(!isPreFlightReady || isSessionBusy || orchestrator.isSigningIn)

                if orchestrator.canForceStopRemoteRuntime {
                    FLXButton(
                        AppStrings.text(.forceStopButton, language: language),
                        systemImage: "stop.circle.fill",
                        role: .destructive,
                        variant: .outline
                    ) {
                        Task { await orchestrator.stopSession() }
                    }
                }
            }
        }
    }
}
