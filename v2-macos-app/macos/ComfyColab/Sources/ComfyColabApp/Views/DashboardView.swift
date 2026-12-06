import AppKit
import ComfyColabCore
import SwiftUI

struct DashboardView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator

    @State private var selectedGPU: GPUConfig = .default
    @State private var isLogDrawerExpanded: Bool = false
    @State private var isCheckingSessions: Bool = false
    @State private var isModelDownloaderPresented: Bool = false

    private var language: AppLanguage {
        orchestrator.settings.language
    }

    private var isSessionBusy: Bool {
        orchestrator.state.isActiveSession || orchestrator.state == .preFlight
    }

    private var isStoppingExistingSession: Bool {
        orchestrator.stoppingExistingSessionID != nil
    }

    private var shouldShowProgressTracker: Bool {
        switch orchestrator.state {
        case .idle, .error:
            return false
        default:
            return true
        }
    }

    private var authPresentation: AuthPromptPresentation? {
        AuthPromptPresentation(from: orchestrator.state)
    }

    var body: some View {
        NavigationSplitView {
            sidebarContent
                .navigationSplitViewColumnWidth(min: 220, ideal: 245, max: 280)
        } detail: {
            ZStack {
                LiquidGlassCanvasBackdrop(accentColor: orchestrator.state.accentColor)

                if orchestrator.settings.openMode == .embeddedWebView,
                   let workspaceURL = activeEmbeddedWorkspaceURL {
                    ComfyWebView(
                        url: workspaceURL,
                        language: language,
                        accentColor: orchestrator.state.accentColor,
                        isWorkspaceActive: controller.selectedSection == .workspace,
                        reconnectAttempt: activeReconnectAttempt,
                        onOpenExternalBrowser: {
                            orchestrator.openComfyUIInBrowser()
                        }
                    )
                    .opacity(controller.selectedSection == .workspace ? 1 : 0)
                    .allowsHitTesting(controller.selectedSection == .workspace)
                    .accessibilityHidden(controller.selectedSection != .workspace)
                }

                switch controller.selectedSection {
                case .overview:
                    overviewDetailView
                case .workspace:
                    if orchestrator.settings.openMode != .embeddedWebView || activeEmbeddedWorkspaceURL == nil {
                        workspaceEmptyOrExternalView
                    }
                case .logs:
                    LogConsoleView(orchestrator: orchestrator, compact: false)
                        .padding(20)
                }
            }
        }
        .preferredColorScheme(.dark)
        .sheet(
            item: Binding(
                get: { authPresentation },
                set: { _ in }
            )
        ) { presentation in
            AuthPromptSheet(presentation: presentation, orchestrator: orchestrator)
        }
        .sheet(isPresented: $isModelDownloaderPresented) {
            ModelDownloaderSheet(orchestrator: orchestrator)
        }
    }

    // MARK: - Sidebar

    private var sidebarContent: some View {
        ZStack {
            LiquidGlassCanvasBackdrop(accentColor: orchestrator.state.accentColor)

            VStack(alignment: .leading, spacing: 16) {
                HStack(spacing: 10) {
                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(orchestrator.state.accentColor)
                        .frame(width: 36, height: 36)
                        .liquidGlassPill(tint: orchestrator.state.accentColor)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(AppStrings.text(.appName, language: language))
                            .font(.system(size: 16, weight: .bold))
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                        Text(AppStrings.text(.appSubtitle, language: language))
                            .font(.system(size: 11))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                            .lineLimit(2)
                    }
                }
                .padding(.horizontal, 12)
                .padding(.top, 14)

                VStack(spacing: 6) {
                    ForEach(DashboardSection.allCases) { section in
                        sidebarButton(for: section)
                    }
                }
                .padding(.horizontal, 10)

                Spacer()

                VStack(alignment: .leading, spacing: 10) {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 12))
                            .foregroundStyle(LiquidGlassPalette.amberAccent)
                            .padding(.top, 2)
                        Text(AppStrings.text(.paidColabDisclosure, language: language))
                            .font(.system(size: 11))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .padding(12)
                    .liquidGlassCard(cornerRadius: 14, tint: LiquidGlassPalette.amberAccent)

                    HStack(spacing: 8) {
                        SettingsLink {
                            Label(
                                AppStrings.text(.settingsTitle, language: language),
                                systemImage: "gearshape.fill"
                            )
                            .frame(maxWidth: .infinity, alignment: .leading)
                        }
                        .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.slateAccent)
                    }
                }
                .padding(12)
            }
        }
    }

    private func sidebarButton(for section: DashboardSection) -> some View {
        let isSelected = controller.selectedSection == section
        return Button {
            controller.selectedSection = section
        } label: {
            HStack(spacing: 10) {
                Image(systemName: section.symbolName)
                    .font(.system(size: 13, weight: .semibold))
                    .frame(width: 20)
                Text(section.title(language: language))
                    .font(.system(size: 13, weight: isSelected ? .semibold : .medium))
                Spacer()
                if section == .logs && !orchestrator.logs.isEmpty {
                    Text("\(orchestrator.logs.count)")
                        .font(.system(size: 10, weight: .semibold).monospacedDigit())
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .liquidGlassPill(tint: LiquidGlassPalette.indigoAccent)
                }
            }
            .foregroundStyle(isSelected ? LiquidGlassPalette.textPrimary : LiquidGlassPalette.textSecondary)
            .padding(.horizontal, 12)
            .padding(.vertical, 9)
            .background {
                if isSelected {
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(orchestrator.state.accentColor.opacity(0.22))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(orchestrator.state.accentColor.opacity(0.45), lineWidth: 1)
                        )
                }
            }
        }
        .buttonStyle(.plain)
    }

    // MARK: - Overview Workspace

    private var overviewDetailView: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) {
                heroStatusCard

                if shouldShowPreFlightCard {
                    preFlightCard
                }

                if !orchestrator.existingSessions.isEmpty && !isSessionBusy {
                    reattachBannerCard
                }

                if shouldShowProgressTracker {
                    progressTrackerCard
                }

                hardwareAndPreferencesGrid

                if shouldShowTelemetryStrip {
                    telemetryStripSection
                }

                collapsibleLogSection
            }
            .padding(22)
        }
    }

    private var shouldShowPreFlightCard: Bool {
        if orchestrator.preFlightReport?.isReady == false {
            return true
        }
        return !isSessionBusy || controller.preFlightActionError != nil
    }

    private var shouldShowTelemetryStrip: Bool {
        switch orchestrator.state {
        case .ready, .reconnecting:
            return true
        default:
            return orchestrator.telemetry != nil
        }
    }

    // MARK: - Hero Status Card

    private var heroStatusCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 14) {
                ZStack {
                    Circle()
                        .fill(orchestrator.state.accentColor.opacity(0.16))
                        .frame(width: 46, height: 46)
                    Image(systemName: orchestrator.state.symbolName)
                        .font(.system(size: 20, weight: .semibold))
                        .foregroundStyle(orchestrator.state.accentColor)
                }
                .liquidGlassPill(tint: orchestrator.state.accentColor)

                VStack(alignment: .leading, spacing: 4) {
                    Text(orchestrator.state.localizedStatusTitle(language: language))
                        .font(.system(size: 20, weight: .bold))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                    HStack(spacing: 8) {
                        sessionChip(
                            icon: "server.rack",
                            text: "\(AppStrings.text(.sessionNameLabel, language: language)): \(orchestrator.activeSessionName ?? orchestrator.settings.sessionName)"
                        )

                        if let localURL = orchestrator.activeLocalURL {
                            Button {
                                NSPasteboard.general.clearContents()
                                NSPasteboard.general.setString(localURL.absoluteString, forType: .string)
                            } label: {
                                sessionChip(
                                    icon: "link",
                                    text: localURL.absoluteString,
                                    tint: LiquidGlassPalette.emeraldAccent
                                )
                            }
                            .buttonStyle(.plain)
                            .help(AppStrings.text(.logConsoleCopy, language: language))
                        }
                    }
                }

                Spacer()

                heroActionButtons
            }

            if case .reconnecting(let attempt, let maxAttempts) = orchestrator.state {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text("\(AppStrings.text(.reconnectBannerText, language: language)) (\(attempt)/\(maxAttempts))")
                        .font(.system(size: 12, weight: .medium).monospacedDigit())
                        .foregroundStyle(LiquidGlassPalette.orangeAccent)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .liquidGlassPill(tint: LiquidGlassPalette.orangeAccent)
            }

            if case .error(let appError) = orchestrator.state {
                HStack(alignment: .top, spacing: 10) {
                    Image(systemName: "exclamationmark.octagon.fill")
                        .foregroundStyle(LiquidGlassPalette.redAccent)
                    Text(appError.localizedMessage(language: language))
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)
                        .fixedSize(horizontal: false, vertical: true)
                    Spacer()
                }
                .padding(12)
                .background(
                    LiquidGlassPalette.redAccent.opacity(0.14),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                        .strokeBorder(LiquidGlassPalette.redAccent.opacity(0.45), lineWidth: 1)
                )
            }
        }
        .padding(18)
        .liquidGlassCard(cornerRadius: 20, tint: orchestrator.state.accentColor)
    }

    private func sessionChip(icon: String, text: String, tint: Color? = nil) -> some View {
        HStack(spacing: 5) {
            Image(systemName: icon)
                .font(.system(size: 10, weight: .semibold))
            Text(text)
                .font(.system(size: 11, weight: .medium).monospacedDigit())
        }
        .foregroundStyle(LiquidGlassPalette.textSecondary)
        .padding(.horizontal, 9)
        .padding(.vertical, 4)
        .liquidGlassPill(tint: tint)
    }

    @ViewBuilder
    private var heroActionButtons: some View {
        LiquidGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                switch orchestrator.state {
                case .idle:
                    Button {
                        Task {
                            await orchestrator.startSession(gpu: selectedGPU)
                        }
                    } label: {
                        Label(
                            AppStrings.text(.startGPUButton, language: language),
                            systemImage: "play.fill"
                        )
                    }
                    .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.indigoAccent)
                    .disabled(isStoppingExistingSession)

                case .error:
                    Button {
                        Task {
                            await orchestrator.startSession(gpu: selectedGPU)
                        }
                    } label: {
                        Label(
                            AppStrings.text(.retryButton, language: language),
                            systemImage: "arrow.clockwise"
                        )
                    }
                    .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.indigoAccent)
                    .disabled(isStoppingExistingSession)

                    if orchestrator.canForceStopRemoteRuntime {
                        Button {
                            Task {
                                await orchestrator.stopSession()
                            }
                        } label: {
                            Label(
                                AppStrings.text(.forceStopButton, language: language),
                                systemImage: "stop.fill"
                            )
                        }
                        .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                    }

                case .ready:
                    Button {
                        controller.openComfyUI()
                    } label: {
                        Label(
                            AppStrings.text(.openComfyUIButton, language: language),
                            systemImage: "arrow.up.forward.app.fill"
                        )
                    }
                    .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.emeraldAccent)

                    if orchestrator.settings.openMode == .embeddedWebView {
                        Button {
                            orchestrator.openComfyUIInBrowser()
                        } label: {
                            Label(
                                AppStrings.text(.openExternalBrowserButton, language: language),
                                systemImage: "safari"
                            )
                        }
                        .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.cyanAccent)
                    }

                    Button {
                        isModelDownloaderPresented = true
                    } label: {
                        HStack(spacing: 6) {
                            if orchestrator.isDownloadingModel {
                                ProgressView()
                                    .controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.down.circle.fill")
                            }
                            Text(AppStrings.text(.downloaderButton, language: language))
                        }
                    }
                    .liquidGlassButton(
                        prominent: false,
                        tint: orchestrator.isDownloadingModel
                            ? LiquidGlassPalette.cyanAccent
                            : LiquidGlassPalette.indigoAccent
                    )
                    .disabled(orchestrator.state == .stopping)
                    .help(
                        orchestrator.isDownloadingModel
                            ? AppStrings.text(.downloaderDownloadingStatus, language: language)
                            : AppStrings.text(.downloaderTitle, language: language)
                    )

                    Button {
                        Task {
                            await orchestrator.stopSession()
                        }
                    } label: {
                        Label(
                            AppStrings.text(.stopGPUButton, language: language),
                            systemImage: "power"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)

                case .stopping:
                    ProgressView()
                        .controlSize(.small)
                        .accessibilityLabel(AppStrings.text(.statusStopping, language: language))

                case .preFlight, .waitingForColabAuth, .provisioning, .waitingForDriveAuth, .bootstrapping, .reconnecting:
                    Button {
                        Task {
                            await orchestrator.stopSession()
                        }
                    } label: {
                        Label(
                            AppStrings.text(
                                orchestrator.canForceStopRemoteRuntime ? .forceStopButton : .cancelButton,
                                language: language
                            ),
                            systemImage: "stop.fill"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                }
            }
        }
    }

    // MARK: - Pre-Flight Checklist Card

    private var preFlightCard: some View {
        let report = orchestrator.preFlightReport ?? controller.preFlightService.inspectEnvironment()
        let tint = report.isReady ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.amberAccent

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    AppStrings.text(.preFlightTitle, language: language),
                    systemImage: report.isReady ? "checkmark.shield.fill" : "wrench.and.screwdriver.fill"
                )
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                Spacer()

                if report.isReady {
                    Text(AppStrings.text(.preFlightReady, language: language))
                        .font(.system(size: 11, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .liquidGlassPill(tint: LiquidGlassPalette.emeraldAccent)
                }

                LiquidGlassContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        Button {
                            orchestrator.refreshPreFlight()
                        } label: {
                            Label(
                                AppStrings.text(.preFlightRefreshAction, language: language),
                                systemImage: "arrow.clockwise"
                            )
                        }
                        .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.slateAccent)
                        .disabled(controller.isRepairingPreFlight)

                        if !report.isReady {
                            Button {
                                Task {
                                    await controller.repairAllPreFlightPrerequisites()
                                }
                            } label: {
                                if controller.isRepairingPreFlight {
                                    HStack(spacing: 6) {
                                        ProgressView().controlSize(.mini)
                                        Text(AppStrings.text(.preFlightInstalling, language: language))
                                    }
                                } else {
                                    Label(
                                        AppStrings.text(.preFlightMissingAction, language: language),
                                        systemImage: "wand.and.stars"
                                    )
                                }
                            }
                            .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.amberAccent)
                            .disabled(controller.isRepairingPreFlight)
                        }
                    }
                }
            }

            if !report.isReady || controller.preFlightActionError != nil {
                VStack(spacing: 8) {
                    preFlightRow(
                        title: AppStrings.text(.preFlightColabCLI, language: language),
                        detail: report.colabBinaryURL?.path,
                        isOK: report.colabBinaryURL != nil,
                        actionTitle: AppStrings.text(.preFlightInstallCLIShort, language: language),
                        actionDisabled: controller.isRepairingPreFlight || report.uvBinaryURL == nil
                    ) {
                        Task { await controller.installColabCLIOnly() }
                    }

                    if report.colabBinaryURL == nil && report.uvBinaryURL == nil {
                        Text(AppStrings.text(.preFlightUvMissingHint, language: language))
                            .font(.system(size: 11.5))
                            .foregroundStyle(LiquidGlassPalette.amberAccent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.leading, 26)
                    }

                    preFlightRow(
                        title: AppStrings.text(.preFlightSSHKey, language: language),
                        detail: nil,
                        isOK: report.hasSSHKey,
                        actionTitle: AppStrings.text(.preFlightGenerateSSHKey, language: language),
                        actionDisabled: controller.isRepairingPreFlight
                    ) {
                        controller.generateSSHKeyOnly()
                    }

                    preFlightRow(
                        title: AppStrings.text(.preFlightCLISettings, language: language),
                        detail: nil,
                        isOK: report.updateCheckDisabled,
                        actionTitle: AppStrings.text(.preFlightApplyCLISettings, language: language),
                        actionDisabled: controller.isRepairingPreFlight
                    ) {
                        controller.applyCLISettingsOnly()
                    }

                    if let errorText = controller.preFlightActionError {
                        Text(errorText)
                            .font(.system(size: 12))
                            .foregroundStyle(LiquidGlassPalette.redAccent)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(.top, 2)
                    }
                }
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 16, tint: tint)
    }

    private func preFlightRow(
        title: String,
        detail: String?,
        isOK: Bool,
        actionTitle: String,
        actionDisabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isOK ? "checkmark.circle.fill" : "xmark.circle.fill")
                .font(.system(size: 14))
                .foregroundStyle(isOK ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.amberAccent)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                if let detail {
                    Text(detail)
                        .font(.system(size: 10.5, design: .monospaced))
                        .foregroundStyle(LiquidGlassPalette.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }
            }

            Spacer()

            if !isOK {
                Button(actionTitle, action: action)
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.amberAccent)
                    .disabled(actionDisabled)
            }
        }
        .padding(.vertical, 2)
    }

    // MARK: - Re-attach Banner

    private var reattachBannerCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Label(
                        AppStrings.text(.reattachBannerTitle, language: language),
                        systemImage: "link.circle.fill"
                    )
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Text(AppStrings.text(.reattachBannerSubtitle, language: language))
                        .font(.system(size: 12))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                }

                Spacer()

                Button {
                    Task {
                        isCheckingSessions = true
                        await orchestrator.checkExistingSessions()
                        isCheckingSessions = false
                    }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.cyanAccent)
                .disabled(isCheckingSessions || isStoppingExistingSession)
                .accessibilityLabel(AppStrings.text(.reattachCheckButton, language: language))
                .help(AppStrings.text(.reattachCheckButton, language: language))
            }

            ForEach(orchestrator.existingSessions) { record in
                HStack(spacing: 12) {
                    VStack(alignment: .leading, spacing: 2) {
                        HStack(spacing: 8) {
                            Text(record.id)
                                .font(.system(size: 13, weight: .bold, design: .monospaced))
                                .foregroundStyle(LiquidGlassPalette.textPrimary)

                            Text(record.gpu ?? "CPU")
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(LiquidGlassPalette.cyanAccent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 2)
                                .liquidGlassPill(tint: LiquidGlassPalette.cyanAccent)

                            Text(record.status)
                                .font(.system(size: 11))
                                .foregroundStyle(LiquidGlassPalette.textSecondary)
                        }
                    }

                    Spacer()

                    LiquidGlassContainer(spacing: 8) {
                        HStack(spacing: 8) {
                            Button {
                                Task {
                                    await orchestrator.reattachSession(record)
                                }
                            } label: {
                                Text(AppStrings.text(.reattachButton, language: language))
                            }
                            .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.cyanAccent)
                            .disabled(isStoppingExistingSession || isCheckingSessions)

                            Button {
                                Task {
                                    await orchestrator.stopExistingSession(record)
                                }
                            } label: {
                                if orchestrator.stoppingExistingSessionID == record.id {
                                    ProgressView().controlSize(.mini)
                                } else {
                                    Text(AppStrings.text(.stopExistingSessionButton, language: language))
                                }
                            }
                            .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                            .disabled(isStoppingExistingSession)
                        }
                    }
                }
                .padding(10)
                .background(
                    Color.white.opacity(0.04),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 16, tint: LiquidGlassPalette.cyanAccent)
    }

    // MARK: - 4-Stage Progress Tracker

    private var progressTrackerCard: some View {
        let activeStageIndex = orchestrator.state.macroStageIndex
        let steps: [(Int, String, String)] = [
            (1, AppStrings.text(.stepEnvCheck, language: language), "checkmark.shield"),
            (2, AppStrings.text(.stepProvisioning, language: language), "cpu"),
            (3, AppStrings.text(.stepDriveMount, language: language), "externaldrive"),
            (4, AppStrings.text(.stepComfyBootstrap, language: language), "bolt.fill")
        ]

        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(AppStrings.text(.progressStepsTitle, language: language))
                    .font(.system(size: 13.5, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                Spacer()

                if case .bootstrapping(let stage, let progress) = orchestrator.state {
                    Text("\(AppStrings.text(stage.stringKey, language: language)) · \(Int((progress * 100).rounded()))%")
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(LiquidGlassPalette.amberAccent)
                }
            }

            HStack(spacing: 10) {
                ForEach(steps, id: \.0) { index, title, icon in
                    let isCompleted = activeStageIndex > index
                    let isCurrent = activeStageIndex == index
                    let color: Color = isCompleted
                        ? LiquidGlassPalette.emeraldAccent
                        : (isCurrent ? orchestrator.state.accentColor : LiquidGlassPalette.slateAccent)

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

            if case .bootstrapping(_, let progress) = orchestrator.state {
                ProgressView(value: progress)
                    .tint(LiquidGlassPalette.amberAccent)
                    .controlSize(.small)
            }
        }
        .padding(16)
        .liquidGlassCard(cornerRadius: 16, tint: orchestrator.state.accentColor)
    }

    // MARK: - Hardware & Quick Settings Grid

    private var hardwareAndPreferencesGrid: some View {
        LiquidGlassContainer(spacing: 14) {
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: 340), spacing: 14, alignment: .top)],
                spacing: 14
            ) {
                gpuConfigurationCard
                    .frame(maxHeight: .infinity, alignment: .top)
                runtimePreferencesCard
                    .frame(maxHeight: .infinity, alignment: .top)
            }
        }
    }

    private var gpuConfigurationCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    AppStrings.text(.gpuSectionTitle, language: language),
                    systemImage: "cpu.fill"
                )
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                Spacer()

                if orchestrator.existingSessions.isEmpty && !isSessionBusy {
                    Button {
                        Task {
                            isCheckingSessions = true
                            await orchestrator.checkExistingSessions()
                            isCheckingSessions = false
                        }
                    } label: {
                        HStack(spacing: 4) {
                            if isCheckingSessions {
                                ProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "magnifyingglass")
                            }
                            Text(AppStrings.text(.reattachCheckButton, language: language))
                        }
                        .font(.system(size: 11, weight: .medium))
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.cyanAccent)
                    .disabled(isCheckingSessions || isStoppingExistingSession)
                }
            }

            VStack(alignment: .leading, spacing: 8) {
                Text(AppStrings.text(.gpuTypeLabel, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)

                Picker(AppStrings.text(.gpuTypeLabel, language: language), selection: $selectedGPU.gpuType) {
                    ForEach(GPUType.allCases) { gpu in
                        Text(gpu.rawValue).tag(gpu)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .disabled(isSessionBusy || isStoppingExistingSession)

                Text(selectedGPU.gpuType.displayName)
                    .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }

            Toggle(isOn: $selectedGPU.highMem) {
                Text(AppStrings.text(.highMemToggle, language: language))
                    .font(.system(size: 13, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
            }
            .toggleStyle(.switch)
            .disabled(isSessionBusy || isStoppingExistingSession)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 16)
    }

    private var runtimePreferencesCard: some View {
        let idleBinding = Binding<Int>(
            get: { orchestrator.settings.idleStopMinutes },
            set: { newValue in
                var updated = orchestrator.settings
                updated.idleStopMinutes = newValue
                controller.persistSettings(updated)
            }
        )

        let openModeBinding = Binding<OpenMode>(
            get: { orchestrator.settings.openMode },
            set: { newValue in
                var updated = orchestrator.settings
                updated.openMode = newValue
                controller.persistSettings(updated)
            }
        )

        let idleChoices = ([0, 10, 20, 30, 60] + [orchestrator.settings.idleStopMinutes])
            .reduce(into: [Int]()) { result, item in
                if !result.contains(item) { result.append(item) }
            }
            .sorted()

        return VStack(alignment: .leading, spacing: 12) {
            Label(
                AppStrings.text(.settingsAppSectionTitle, language: language),
                systemImage: "slider.horizontal.3"
            )
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(LiquidGlassPalette.textPrimary)

            VStack(alignment: .leading, spacing: 6) {
                Text(AppStrings.text(.idleWatchdogLabel, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)

                Picker(AppStrings.text(.idleWatchdogLabel, language: language), selection: idleBinding) {
                    ForEach(idleChoices, id: \.self) { minutes in
                        if minutes == 0 {
                            Text(AppStrings.text(.idleWatchdogDisabled, language: language)).tag(0)
                        } else {
                            Text("\(minutes) \(AppStrings.text(.minutesUnit, language: language))").tag(minutes)
                        }
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(AppStrings.text(.openModeLabel, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)

                Picker(AppStrings.text(.openModeLabel, language: language), selection: openModeBinding) {
                    Text(AppStrings.text(.settingsOpenModeExternal, language: language))
                        .tag(OpenMode.externalBrowser)
                    Text(AppStrings.text(.settingsOpenModeEmbedded, language: language))
                        .tag(OpenMode.embeddedWebView)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 16)
    }

    // MARK: - Telemetry Strip

    private var telemetryStripSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label(
                    AppStrings.text(.telemetryTitle, language: language),
                    systemImage: "waveform.path.ecg"
                )
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                Spacer()

                if let telemetry = orchestrator.telemetry {
                    Text(telemetry.gpuName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .liquidGlassPill(tint: LiquidGlassPalette.emeraldAccent)
                }
            }

            if let telemetry = orchestrator.telemetry {
                LiquidGlassContainer(spacing: 12) {
                    LazyVGrid(
                        columns: [GridItem(.adaptive(minimum: 185), spacing: 12, alignment: .top)],
                        spacing: 12
                    ) {
                        meterCard(
                            title: AppStrings.text(.telemetryVRAMLabel, language: language),
                            primaryValue: LiquidGlassFormatters.formatPercent(telemetry.vramUsageRatio),
                            subtitle: "\(LiquidGlassFormatters.formatGB(telemetry.vramUsedBytes)) / \(LiquidGlassFormatters.formatGB(telemetry.vramTotalBytes))",
                            ratio: telemetry.vramUsageRatio,
                            tint: LiquidGlassPalette.emeraldAccent
                        )

                        meterCard(
                            title: AppStrings.text(.telemetryRAMLabel, language: language),
                            primaryValue: LiquidGlassFormatters.formatPercent(telemetry.ramUsageRatio),
                            subtitle: "\(LiquidGlassFormatters.formatGB(telemetry.ramUsedBytes)) / \(LiquidGlassFormatters.formatGB(telemetry.ramTotalBytes))",
                            ratio: telemetry.ramUsageRatio,
                            tint: LiquidGlassPalette.cyanAccent
                        )

                        queueTelemetryCard(telemetry: telemetry)
                        idleAndUptimeCard
                    }
                }
            } else {
                HStack(spacing: 10) {
                    ProgressView().controlSize(.small)
                    Text(AppStrings.text(.telemetryWaitingData, language: language))
                        .font(.system(size: 12.5))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                }
                .padding(14)
                .frame(maxWidth: .infinity, alignment: .leading)
                .liquidGlassCard(cornerRadius: 14)
            }
        }
    }

    private func meterCard(
        title: String,
        primaryValue: String,
        subtitle: String,
        ratio: Double,
        tint: Color
    ) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(title)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                Spacer()
                Text(primaryValue)
                    .font(.system(size: 15, weight: .bold).monospacedDigit())
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
            }

            ProgressView(value: max(0, min(1, ratio)))
                .tint(ratio > 0.90 ? LiquidGlassPalette.redAccent : tint)
                .controlSize(.small)

            Text(subtitle)
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(LiquidGlassPalette.textTertiary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 14, tint: tint)
    }

    private func queueTelemetryCard(telemetry: TelemetrySnapshot) -> some View {
        let isBusyQueue = telemetry.hasActiveQueueWork
        let tint = isBusyQueue ? LiquidGlassPalette.amberAccent : LiquidGlassPalette.slateAccent
        return VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(AppStrings.text(.telemetryQueueLabel, language: language))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                Spacer()
                Text(
                    isBusyQueue
                        ? "\(telemetry.queueRunningCount + telemetry.queuePendingCount)"
                        : AppStrings.text(.telemetryQueueIdle, language: language)
                )
                .font(.system(size: 15, weight: .bold).monospacedDigit())
                .foregroundStyle(isBusyQueue ? LiquidGlassPalette.amberAccent : LiquidGlassPalette.textPrimary)
            }

            Text(
                "\(telemetry.queueRunningCount) \(AppStrings.text(.telemetryQueueRunning, language: language)) · \(telemetry.queuePendingCount) \(AppStrings.text(.telemetryQueuePending, language: language))"
            )
            .font(.system(size: 11.5).monospacedDigit())
            .foregroundStyle(LiquidGlassPalette.textSecondary)
            .lineLimit(1)

            Text(AppStrings.text(.activeSessionNotice, language: language))
                .font(.system(size: 11))
                .foregroundStyle(LiquidGlassPalette.textTertiary)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 14, tint: tint)
    }

    private var idleAndUptimeCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let limitSeconds = TimeInterval(orchestrator.settings.idleStopMinutes * 60)
            let uptimeSeconds = controller.readySince.map { max(0, context.date.timeIntervalSince($0)) } ?? 0
            let idleText: String = {
                if orchestrator.settings.idleStopMinutes == 0 {
                    return AppStrings.text(.idleWatchdogDisabled, language: language)
                }
                return "\(LiquidGlassFormatters.formatDuration(controller.idleSecondsObserved)) / \(LiquidGlassFormatters.formatDuration(limitSeconds))"
            }()

            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Text(AppStrings.text(.telemetryIdleLabel, language: language))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                    Spacer()
                    if controller.isIdlePaused {
                        Text(AppStrings.text(.telemetryPausedBadge, language: language))
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(LiquidGlassPalette.orangeAccent)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 2)
                            .liquidGlassPill(tint: LiquidGlassPalette.orangeAccent)
                    }
                }

                Text(idleText)
                    .font(.system(size: 14, weight: .bold).monospacedDigit())
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                Text(
                    "\(AppStrings.text(.telemetryUptimeLabel, language: language)): \(LiquidGlassFormatters.formatDuration(uptimeSeconds, includeHours: true))"
                )
                .font(.system(size: 11).monospacedDigit())
                .foregroundStyle(LiquidGlassPalette.textTertiary)
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .leading)
            .liquidGlassCard(cornerRadius: 14, tint: LiquidGlassPalette.indigoAccent)
        }
    }

    // MARK: - Collapsible Log Drawer

    private var collapsibleLogSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack {
                Button {
                    isLogDrawerExpanded.toggle()
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: isLogDrawerExpanded ? "chevron.down" : "chevron.right")
                            .font(.system(size: 11, weight: .bold))
                        Text(AppStrings.text(isLogDrawerExpanded ? .logConsoleHide : .logConsoleShow, language: language))
                            .font(.system(size: 13, weight: .semibold))
                        Text("\(orchestrator.logs.count)")
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2)
                            .liquidGlassPill(tint: LiquidGlassPalette.indigoAccent)
                    }
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.slateAccent)

                Spacer()
            }

            if isLogDrawerExpanded {
                LogConsoleView(orchestrator: orchestrator, compact: true)
                    .frame(height: 270)
            }
        }
    }

    // MARK: - Embedded ComfyUI Workspace

    private var activeEmbeddedWorkspaceURL: URL? {
        switch orchestrator.state {
        case .ready(let localURL):
            return localURL
        case .reconnecting:
            return orchestrator.activeLocalURL
        default:
            return nil
        }
    }

    private var activeReconnectAttempt: (attempt: Int, maxAttempts: Int)? {
        if case .reconnecting(let attempt, let maxAttempts) = orchestrator.state {
            return (attempt, maxAttempts)
        }
        return nil
    }

    private var workspaceEmptyOrExternalView: some View {
        let isExternalReady: Bool = {
            if case .ready = orchestrator.state { return true }
            if case .reconnecting = orchestrator.state, orchestrator.activeLocalURL != nil { return true }
            return false
        }()

        return VStack(spacing: 0) {
            HStack(spacing: 12) {
                Label(
                    AppStrings.text(.workspaceTitle, language: language),
                    systemImage: "macwindow"
                )
                .font(.system(size: 15, weight: .bold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                if let url = orchestrator.activeLocalURL {
                    Text(url.absoluteString)
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .liquidGlassPill(tint: LiquidGlassPalette.emeraldAccent)
                }

                Spacer()

                if isExternalReady {
                    Button {
                        orchestrator.openComfyUIInBrowser()
                    } label: {
                        Label(
                            AppStrings.text(.openExternalBrowserButton, language: language),
                            systemImage: "safari"
                        )
                    }
                    .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.emeraldAccent)
                }
            }
            .padding(16)
            .liquidGlassCard(cornerRadius: 16)
            .padding(20)

            Spacer()

            VStack(spacing: 14) {
                Image(systemName: isExternalReady ? "safari" : "rectangle.dashed")
                    .font(.system(size: 42, weight: .light))
                    .foregroundStyle(
                        isExternalReady
                            ? LiquidGlassPalette.cyanAccent
                            : LiquidGlassPalette.slateAccent
                    )

                Text(
                    AppStrings.text(
                        isExternalReady ? .workspaceExternalModeTitle : .workspaceTitle,
                        language: language
                    )
                )
                .font(.system(size: 18, weight: .bold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                Text(
                    AppStrings.text(
                        isExternalReady ? .workspaceExternalModeSubtitle : .workspaceWaitingSubtitle,
                        language: language
                    )
                )
                .font(.system(size: 13))
                .foregroundStyle(LiquidGlassPalette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 440)

                if isExternalReady {
                    LiquidGlassContainer(spacing: 10) {
                        HStack(spacing: 10) {
                            Button {
                                orchestrator.openComfyUIInBrowser()
                            } label: {
                                Label(
                                    AppStrings.text(.openExternalBrowserButton, language: language),
                                    systemImage: "safari"
                                )
                            }
                            .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.emeraldAccent)

                            Button {
                                var updated = orchestrator.settings
                                updated.openMode = .embeddedWebView
                                controller.persistSettings(updated)
                            } label: {
                                Label(
                                    AppStrings.text(.workspaceSwitchToEmbeddedButton, language: language),
                                    systemImage: "macwindow"
                                )
                            }
                            .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.indigoAccent)
                        }
                    }
                } else {
                    Button {
                        controller.selectedSection = .overview
                    } label: {
                        Text(AppStrings.text(.navOverview, language: language))
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.indigoAccent)
                }
            }
            .padding(32)
            .liquidGlassCard(cornerRadius: 22)

            Spacer()
        }
    }
}
