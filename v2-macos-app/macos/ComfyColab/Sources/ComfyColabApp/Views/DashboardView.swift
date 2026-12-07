import AppKit
import ComfyColabCore
import SwiftUI

struct DashboardView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator

    @State private var selectedConfig: GPUConfig = .default
    @State private var activeAuthPrompt: AuthPromptPresentation?
    @State private var isShowingModelDownloader: Bool = false
    @State private var isCheckingSessions: Bool = false
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    private var language: AppLanguage {
        orchestrator.settings.language
    }

    private var isSessionBusy: Bool {
        orchestrator.state.isActiveSession || orchestrator.state == .preFlight
    }

    private var isPreFlightReady: Bool {
        orchestrator.preFlightReport?.isReady ?? false
    }

    private var isStoppingExistingSession: Bool {
        orchestrator.stoppingExistingSessionID != nil
    }

    private var isAccountSwapBlocked: Bool {
        isSessionBusy ||
            orchestrator.canForceStopRemoteRuntime ||
            orchestrator.isSigningIn ||
            orchestrator.isSwitchingAccount
    }

    private var canShowTelemetry: Bool {
        if orchestrator.telemetry != nil {
            return true
        }
        switch orchestrator.state {
        case .ready, .reconnecting:
            return true
        default:
            return false
        }
    }

    private var activeReconnectAttempt: (attempt: Int, maxAttempts: Int)? {
        if case .reconnecting(let attempt, let maxAttempts) = orchestrator.state {
            return (attempt, maxAttempts)
        }
        return nil
    }

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            sidebarContent
        } detail: {
            detailSurface
        }
        .navigationSplitViewStyle(.balanced)
        .navigationTitle("")
        .toolbar {
            ToolbarItem(placement: .navigation) {
                toolbarStatusCluster
            }
            ToolbarItemGroup(placement: .primaryAction) {
                toolbarPrimaryActions
            }
        }
        .preferredColorScheme(.dark)
        .sheet(item: $activeAuthPrompt) { presentation in
            AuthPromptSheet(
                presentation: presentation,
                orchestrator: orchestrator,
                onCancel: {
                    if orchestrator.isSigningIn {
                        Task { await orchestrator.cancelColabSignIn() }
                    } else {
                        Task { await orchestrator.stopSession() }
                    }
                }
            )
        }
        .sheet(isPresented: $isShowingModelDownloader) {
            ModelDownloaderSheet(orchestrator: orchestrator)
        }
        .onAppear {
            syncAuthPrompt(for: orchestrator.state)
        }
        .onChange(of: orchestrator.state) { _, newState in
            syncAuthPrompt(for: newState)
            if case .ready = newState, orchestrator.settings.openMode == .embeddedWebView {
                controller.selectedSection = .workspace
            }
        }
    }

    private func syncAuthPrompt(for state: AppState) {
        activeAuthPrompt = AuthPromptPresentation(from: state)
    }

    // MARK: - Native Translucent Sidebar

    private var sidebarContent: some View {
        List(DashboardSection.allCases, selection: $controller.selectedSection) { section in
            sidebarRow(for: section)
                .tag(section)
        }
        .listStyle(.sidebar)
        .navigationSplitViewColumnWidth(min: 236, ideal: 252, max: 280)
        .safeAreaInset(edge: .top, spacing: 0) {
            sidebarBrandHeader
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            sidebarFooter
        }
    }

    private var sidebarBrandHeader: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 10) {
                BrandAvatarIconView(
                    size: 32,
                    cornerRadius: 8,
                    fallbackTint: orchestrator.state.accentColor
                )

                VStack(alignment: .leading, spacing: 1) {
                    Text(AppStrings.text(.appName, language: language))
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Text(orchestrator.computeUsage?.formattedCompactSummary ?? "v2.1")
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(
                            orchestrator.computeUsage != nil
                                ? LiquidGlassPalette.cyanAccent
                                : LiquidGlassPalette.textSecondary
                        )
                        .lineLimit(1)
                }

                Spacer(minLength: 0)
            }
            .padding(.horizontal, 14)
            .padding(.top, 12)
            .padding(.bottom, 10)

            Divider()
                .overlay(LiquidGlassPalette.borderSubtle)
        }
    }

    private func sidebarRow(for section: DashboardSection) -> some View {
        HStack(spacing: 10) {
            Image(systemName: section.symbolName)
                .font(.system(size: 13.5, weight: .semibold))
                .foregroundStyle(
                    controller.selectedSection == section
                        ? LiquidGlassPalette.cyanAccent
                        : LiquidGlassPalette.textSecondary
                )
                .frame(width: 18)

            Text(section.title(language: language))
                .font(.system(size: 13, weight: controller.selectedSection == section ? .semibold : .regular))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

            Spacer()

            switch section {
            case .workspace:
                if case .ready = orchestrator.state {
                    Circle()
                        .fill(LiquidGlassPalette.emeraldAccent)
                        .frame(width: 7, height: 7)
                } else if case .reconnecting = orchestrator.state {
                    Circle()
                        .fill(LiquidGlassPalette.orangeAccent)
                        .frame(width: 7, height: 7)
                }

            case .account:
                Image(
                    systemName: (isPreFlightReady && orchestrator.authStatus.isSignedIn)
                        ? "checkmark.circle.fill"
                        : "exclamationmark.circle.fill"
                )
                .font(.system(size: 11.5))
                .foregroundStyle(
                    (isPreFlightReady && orchestrator.authStatus.isSignedIn)
                        ? LiquidGlassPalette.emeraldAccent
                        : LiquidGlassPalette.amberAccent
                )

            case .logs:
                if !orchestrator.logs.isEmpty {
                    Text("\(orchestrator.logs.count)")
                        .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                        .foregroundStyle(LiquidGlassPalette.textTertiary)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 2)
                        .background(Color.white.opacity(0.06), in: Capsule())
                }

            case .overview:
                EmptyView()
            }
        }
        .padding(.vertical, 3)
    }

    private var sidebarFooter: some View {
        VStack(alignment: .leading, spacing: 8) {
            Divider()
                .overlay(LiquidGlassPalette.borderSubtle)

            Menu {
                accountQuickSwitcherMenuContent
            } label: {
                HStack(spacing: 8) {
                    if orchestrator.isSwitchingAccount {
                        ProgressView()
                            .controlSize(.mini)
                    } else {
                        Circle()
                            .fill(
                                orchestrator.authStatus.isSignedIn
                                    ? LiquidGlassPalette.emeraldAccent
                                    : LiquidGlassPalette.amberAccent
                            )
                            .frame(width: 7, height: 7)
                    }

                    Text(
                        orchestrator.isSwitchingAccount
                            ? AppStrings.text(.accountSwitchingStatus, language: language)
                            : (orchestrator.authStatus.email
                                ?? AppStrings.text(.accountSignedOutBadge, language: language))
                    )
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                    .lineLimit(1)
                    .truncationMode(.middle)

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9.5, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.textTertiary)
                }
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(.plain)

            SettingsLink {
                HStack(spacing: 8) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12.5))
                    Text(AppStrings.text(.menuBarSettingsButton, language: language))
                        .font(.system(size: 12))
                    Spacer()
                }
                .foregroundStyle(LiquidGlassPalette.textSecondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 10)
    }

    // MARK: - Unified Toolbar

    private var toolbarStatusCluster: some View {
        HStack(spacing: 8) {
            HStack(spacing: 6) {
                Image(systemName: orchestrator.state.symbolName)
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(orchestrator.state.accentColor)

                Text(orchestrator.state.localizedStatusTitle(language: language))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 5)
            .liquidGlassPill(tint: orchestrator.state.accentColor)

            Menu {
                accountQuickSwitcherMenuContent
            } label: {
                HStack(spacing: 5) {
                    if orchestrator.isSwitchingAccount {
                        ProgressView()
                            .controlSize(.mini)
                    } else {
                        Image(
                            systemName: orchestrator.authStatus.isSignedIn
                                ? "person.crop.circle.badge.checkmark"
                                : "person.crop.circle.badge.exclamationmark"
                        )
                        .font(.system(size: 11.5))
                        .foregroundStyle(
                            orchestrator.authStatus.isSignedIn
                                ? LiquidGlassPalette.emeraldAccent
                                : LiquidGlassPalette.amberAccent
                        )
                    }

                    Text(
                        orchestrator.isSwitchingAccount
                            ? AppStrings.text(.accountSwitchingStatus, language: language)
                            : (orchestrator.authStatus.email
                                ?? AppStrings.text(.accountSignedOutBadge, language: language))
                    )
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .lineLimit(1)

                    Image(systemName: "chevron.up.chevron.down")
                        .font(.system(size: 9, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.textTertiary)
                }
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .liquidGlassPill(
                    tint: orchestrator.authStatus.isSignedIn
                        ? LiquidGlassPalette.emeraldAccent
                        : LiquidGlassPalette.amberAccent
                )
            }
            .menuStyle(.button)
            .menuIndicator(.hidden)
            .buttonStyle(.plain)
            .fixedSize()
        }
    }

    @ViewBuilder
    private var accountQuickSwitcherMenuContent: some View {
        if !orchestrator.savedAccounts.isEmpty {
            ForEach(orchestrator.savedAccounts) { account in
                let isCurrent = orchestrator.authStatus.email?.caseInsensitiveCompare(account.email) == .orderedSame
                Button {
                    Task { await orchestrator.switchToAccount(account) }
                } label: {
                    let balanceSuffix = account.lastBalance.map { " · \(LiquidGlassFormatters.formatComputeUnits($0))" } ?? ""
                    Label(
                        "\(account.email)\(balanceSuffix)",
                        systemImage: isCurrent ? "checkmark.circle.fill" : "person.circle"
                    )
                }
                .disabled(isAccountSwapBlocked)
            }

            Divider()
        }

        Button {
            Task { await orchestrator.addAnotherAccount() }
        } label: {
            Label(
                AppStrings.text(.accountAddAnotherButton, language: language),
                systemImage: "person.badge.plus"
            )
        }
        .disabled(isAccountSwapBlocked || !reportHasColabBinary)

        if orchestrator.authStatus.isSignedIn {
            Button(role: .destructive) {
                Task { await orchestrator.signOutOfColab() }
            } label: {
                Label(
                    AppStrings.text(.accountSignOutButton, language: language),
                    systemImage: "rectangle.portrait.and.arrow.right"
                )
            }
            .disabled(isAccountSwapBlocked)
        }

        Divider()

        Button {
            controller.selectedSection = .account
        } label: {
            Label(
                AppStrings.text(.navAccount, language: language),
                systemImage: "person.crop.circle.badge.checkmark"
            )
        }
    }

    private var toolbarPrimaryActions: some View {
        HStack(spacing: 8) {
            if case .ready = orchestrator.state {
                Button {
                    isShowingModelDownloader = true
                } label: {
                    Label(
                        AppStrings.text(.downloaderButton, language: language),
                        systemImage: "arrow.down.to.line.compact"
                    )
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.indigoAccent)
            }

            if isSessionBusy || orchestrator.canForceStopRemoteRuntime {
                Button {
                    Task { await orchestrator.stopSession() }
                } label: {
                    Label(
                        AppStrings.text(
                            orchestrator.canForceStopRemoteRuntime ? .forceStopButton : .stopGPUButton,
                            language: language
                        ),
                        systemImage: "stop.circle.fill"
                    )
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
            }

            languageSwitchPill
        }
    }

    private var languageSwitchPill: some View {
        Button {
            var updated = orchestrator.settings
            updated.language = (language == .vi) ? .en : .vi
            controller.persistSettings(updated)
        } label: {
            Text(language == .vi ? "VI" : "EN")
                .font(.system(size: 11, weight: .bold).monospaced())
                .foregroundStyle(LiquidGlassPalette.textPrimary)
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
        }
        .buttonStyle(.plain)
        .liquidGlassPill(tint: LiquidGlassPalette.slateAccent)
        .help(AppStrings.text(.settingsLanguage, language: language))
        .accessibilityLabel(AppStrings.text(.settingsLanguage, language: language))
    }

    // MARK: - Detail Surface & Persistent Workspace Mount

    private var detailSurface: some View {
        ZStack {
            LiquidGlassCanvasBackdrop(accentColor: orchestrator.state.accentColor)

            Group {
                switch controller.selectedSection {
                case .overview:
                    overviewContent
                case .account:
                    AccountSetupView(controller: controller, orchestrator: orchestrator)
                case .logs:
                    LogConsoleView(orchestrator: orchestrator)
                        .padding(20)
                case .workspace:
                    if orchestrator.activeLocalURL == nil {
                        workspaceEmptyState
                    } else {
                        Color.clear
                    }
                }
            }

            if let localURL = orchestrator.activeLocalURL {
                ComfyWebView(
                    url: localURL,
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
        }
    }

    private var workspaceEmptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "macwindow.badge.plus")
                .font(.system(size: 38, weight: .light))
                .foregroundStyle(LiquidGlassPalette.cyanAccent)

            Text(AppStrings.text(.workspaceTitle, language: language))
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

            Text(AppStrings.text(.workspaceWaitingSubtitle, language: language))
                .font(.system(size: 13))
                .foregroundStyle(LiquidGlassPalette.textSecondary)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 420)

            Button {
                controller.selectedSection = .overview
            } label: {
                Text(AppStrings.text(.navOverview, language: language))
            }
            .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.indigoAccent)
        }
        .padding(30)
        .elevatedCard(cornerRadius: 20, tint: LiquidGlassPalette.cyanAccent)
        .padding(32)
    }

    // MARK: - Studio Overview

    private var overviewContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                heroBannerCard

                if !orchestrator.existingSessions.isEmpty && !isSessionBusy {
                    reattachBannerCard
                }

                if isSessionBusy || orchestrator.state == .stopping {
                    progressTrackerCard
                }

                hardwareAndPreferencesGrid

                if canShowTelemetry || orchestrator.computeUsage != nil || orchestrator.authStatus.isSignedIn {
                    telemetryStripCard
                }

                if !orchestrator.logs.isEmpty {
                    recentLogsPreviewCard
                }
            }
            .frame(maxWidth: 980, alignment: .leading)
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    // MARK: - Hero Banner

    private var heroBannerCard: some View {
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
                            Text(sessionName)
                                .font(.system(size: 11, weight: .medium, design: .monospaced))
                                .foregroundStyle(LiquidGlassPalette.textSecondary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .liquidGlassPill(tint: LiquidGlassPalette.slateAccent)
                        }

                        if let port = orchestrator.activeLocalPort {
                            Text(":\(port)")
                                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                                .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 3)
                                .liquidGlassPill(tint: LiquidGlassPalette.emeraldAccent)
                        }
                    }

                    Text(AppStrings.text(.appSubtitle, language: language))
                        .font(.system(size: 19, weight: .bold))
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

                    Button {
                        controller.selectedSection = .account
                    } label: {
                        Text(AppStrings.text(.navAccount, language: language))
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.amberAccent)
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

                    Button {
                        if reportHasColabBinary {
                            Task { await orchestrator.signInToColab() }
                        } else {
                            controller.selectedSection = .account
                        }
                    } label: {
                        Text(AppStrings.text(.accountSignInButton, language: language))
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.indigoAccent)
                    .disabled(orchestrator.isSigningIn)
                }
                .padding(11)
                .background(
                    LiquidGlassPalette.indigoAccent.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 11, style: .continuous)
                )
            }
        }
        .padding(20)
        .elevatedCard(cornerRadius: 18, tint: orchestrator.state.accentColor)
    }

    private var reportHasColabBinary: Bool {
        orchestrator.preFlightReport?.colabBinaryURL != nil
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
                "\(AppStrings.text(.gpuTypeLabel, language: language)): \(selectedConfig.gpuType.displayName)\(selectedConfig.highMem ? " · High-RAM" : "")"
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
                    Button {
                        controller.openComfyUI()
                    } label: {
                        Label(
                            AppStrings.text(.openComfyUIButton, language: language),
                            systemImage: "arrow.up.forward.app.fill"
                        )
                    }
                    .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.emeraldAccent)

                    Button {
                        isShowingModelDownloader = true
                    } label: {
                        Label(
                            AppStrings.text(.downloaderButton, language: language),
                            systemImage: "arrow.down.to.line.compact"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.indigoAccent)
                }

                Button {
                    Task { await orchestrator.stopSession() }
                } label: {
                    Label(
                        AppStrings.text(.stopGPUButton, language: language),
                        systemImage: "stop.circle.fill"
                    )
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)

            case .preFlight, .waitingForColabAuth, .provisioning, .waitingForDriveAuth, .bootstrapping, .reconnecting:
                Button {
                    Task { await orchestrator.stopSession() }
                } label: {
                    Label(
                        AppStrings.text(
                            orchestrator.canForceStopRemoteRuntime ? .forceStopButton : .stopGPUButton,
                            language: language
                        ),
                        systemImage: "stop.circle.fill"
                    )
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)

            case .stopping:
                HStack(spacing: 6) {
                    ProgressView().controlSize(.small)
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
                    return .startGPUButton
                }()

                Button {
                    Task { await orchestrator.startSession(gpu: selectedConfig) }
                } label: {
                    Label(
                        AppStrings.text(actionKey, language: language),
                        systemImage: "play.fill"
                    )
                }
                .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.indigoAccent)
                .disabled(!isPreFlightReady || isSessionBusy || orchestrator.isSigningIn)

                if orchestrator.canForceStopRemoteRuntime {
                    Button {
                        Task { await orchestrator.stopSession() }
                    } label: {
                        Label(
                            AppStrings.text(.forceStopButton, language: language),
                            systemImage: "stop.circle.fill"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                }
            }
        }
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
            }

            ForEach(orchestrator.existingSessions) { record in
                HStack(spacing: 12) {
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

                    Spacer()

                    Button {
                        Task { await orchestrator.reattachSession(record) }
                    } label: {
                        Text(AppStrings.text(.reattachButton, language: language))
                    }
                    .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.cyanAccent)
                    .disabled(isStoppingExistingSession || isCheckingSessions)

                    Button {
                        Task { await orchestrator.stopExistingSession(record) }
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
                .padding(10)
                .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            }
        }
        .padding(16)
        .elevatedCard(cornerRadius: 16, tint: LiquidGlassPalette.cyanAccent)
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
        .elevatedCard(cornerRadius: 16, tint: orchestrator.state.accentColor)
    }

    // MARK: - 2-Column Hardware & Preferences Grid

    private var hardwareAndPreferencesGrid: some View {
        Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 16) {
            GridRow {
                gpuConfigurationCard
                runtimePreferencesCard
            }
        }
    }

    private var gpuConfigurationCard: some View {
        let gpuOptions: [GPUType] = [.t4, .l4, .a100, .h100]
        return VStack(alignment: .leading, spacing: 12) {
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

            LazyVGrid(
                columns: [
                    GridItem(.flexible(), spacing: 10),
                    GridItem(.flexible(), spacing: 10)
                ],
                spacing: 10
            ) {
                ForEach(gpuOptions) { gpu in
                    let isSelected = selectedConfig.gpuType == gpu
                    Button {
                        selectedConfig.gpuType = gpu
                    } label: {
                        VStack(alignment: .leading, spacing: 5) {
                            HStack {
                                Text(gpu.rawValue)
                                    .font(.system(size: 14, weight: .bold))
                                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                                Spacer()
                                Text(gpu.vramSpecBadge)
                                    .font(.system(size: 10, weight: .semibold).monospacedDigit())
                                    .foregroundStyle(
                                        isSelected
                                            ? LiquidGlassPalette.cyanAccent
                                            : LiquidGlassPalette.textSecondary
                                    )
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(
                                        (isSelected ? LiquidGlassPalette.cyanAccent : Color.white).opacity(0.10),
                                        in: Capsule()
                                    )
                            }

                            Text(gpu.tierSubtitle(language: language))
                                .font(.system(size: 11))
                                .foregroundStyle(LiquidGlassPalette.textSecondary)
                                .lineLimit(2)
                                .multilineTextAlignment(.leading)
                        }
                        .padding(11)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            (isSelected ? LiquidGlassPalette.indigoAccent : Color.white)
                                .opacity(isSelected ? 0.18 : 0.04),
                            in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .strokeBorder(
                                    isSelected
                                        ? LiquidGlassPalette.cyanAccent.opacity(0.65)
                                        : LiquidGlassPalette.borderSubtle,
                                    lineWidth: isSelected ? 1.5 : 1
                                )
                        )
                    }
                    .buttonStyle(.plain)
                    .disabled(isSessionBusy)
                }
            }

            Toggle(
                AppStrings.text(.highMemToggle, language: language),
                isOn: $selectedConfig.highMem
            )
            .toggleStyle(.switch)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(LiquidGlassPalette.textPrimary)
            .disabled(isSessionBusy)

            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .elevatedCard(cornerRadius: 16)
    }

    private var runtimePreferencesCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(
                AppStrings.text(.settingsAppSectionTitle, language: language),
                systemImage: "slider.horizontal.3"
            )
            .font(.system(size: 14, weight: .semibold))
            .foregroundStyle(LiquidGlassPalette.textPrimary)

            VStack(alignment: .leading, spacing: 6) {
                Text(AppStrings.text(.openModeLabel, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)

                Picker(
                    AppStrings.text(.openModeLabel, language: language),
                    selection: Binding(
                        get: { orchestrator.settings.openMode },
                        set: { newMode in
                            var updated = orchestrator.settings
                            updated.openMode = newMode
                            controller.persistSettings(updated)
                        }
                    )
                ) {
                    Text(AppStrings.text(.settingsOpenModeExternal, language: language))
                        .tag(OpenMode.externalBrowser)
                    Text(AppStrings.text(.settingsOpenModeEmbedded, language: language))
                        .tag(OpenMode.embeddedWebView)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .tint(LiquidGlassPalette.indigoAccent)
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(AppStrings.text(.idleWatchdogLabel, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)

                HStack(spacing: 6) {
                    ForEach([0, 10, 20, 30, 60], id: \.self) { preset in
                        Button {
                            var updated = orchestrator.settings
                            updated.idleStopMinutes = preset
                            controller.persistSettings(updated)
                        } label: {
                            Text(
                                preset == 0
                                    ? AppStrings.text(.idleWatchdogDisabled, language: language)
                                    : "\(preset) \(AppStrings.text(.minutesUnit, language: language))"
                            )
                            .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        }
                        .liquidGlassButton(
                            prominent: orchestrator.settings.idleStopMinutes == preset,
                            tint: LiquidGlassPalette.indigoAccent
                        )
                    }
                }
            }

            Divider()
                .overlay(LiquidGlassPalette.borderSubtle)

            HStack {
                VStack(alignment: .leading, spacing: 2) {
                    Text("\(AppStrings.text(.sessionNameLabel, language: language)): \(orchestrator.settings.sessionName)")
                        .font(.system(size: 11.5, design: .monospaced))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                    Text("\(AppStrings.text(.settingsDriveDataPath, language: language)): \(orchestrator.settings.driveDataPath)")
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(LiquidGlassPalette.textTertiary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                }

                Spacer()

                SettingsLink {
                    Label(
                        AppStrings.text(.menuBarSettingsButton, language: language),
                        systemImage: "gearshape"
                    )
                    .font(.system(size: 11.5, weight: .medium))
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.slateAccent)
            }

            Spacer(minLength: 0)
        }
        .padding(16)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .elevatedCard(cornerRadius: 16)
    }

    // MARK: - Live Telemetry Strip

    private var telemetryStripCard: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            telemetryStripBody(at: context.date)
        }
    }

    @ViewBuilder
    private func telemetryStripBody(at now: Date) -> some View {
        let limitSeconds = TimeInterval(orchestrator.settings.idleStopMinutes * 60)
        let uptime = controller.readySince.map { max(0, now.timeIntervalSince($0)) } ?? 0
        let idleValue: String = orchestrator.settings.idleStopMinutes == 0
            ? AppStrings.text(.idleWatchdogDisabled, language: language)
            : "\(LiquidGlassFormatters.formatDuration(controller.idleSecondsObserved)) / \(LiquidGlassFormatters.formatDuration(limitSeconds))"

        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 10) {
                Label(
                    AppStrings.text(.telemetryTitle, language: language),
                    systemImage: "waveform.path.ecg"
                )
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                Spacer()

                if orchestrator.authStatus.isSignedIn {
                    Button {
                        Task { await orchestrator.refreshComputeUsage() }
                    } label: {
                        Label(
                            AppStrings.text(.telemetryRefreshUsageButton, language: language),
                            systemImage: "arrow.clockwise"
                        )
                        .font(.system(size: 11, weight: .medium))
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.cyanAccent)
                }

                if canShowTelemetry {
                    Text("\(AppStrings.text(.telemetryUptimeLabel, language: language)): \(LiquidGlassFormatters.formatDuration(uptime, includeHours: true))")
                        .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                }
            }

            if orchestrator.telemetry != nil || orchestrator.authStatus.isSignedIn || orchestrator.computeUsage != nil {
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: 175), spacing: 10)],
                    spacing: 10
                ) {
                    if let telemetry = orchestrator.telemetry {
                        telemetryMetricTile(
                            title: AppStrings.text(.telemetryGPULabel, language: language),
                            value: telemetry.gpuName,
                            detail: "\(LiquidGlassFormatters.formatGB(telemetry.vramTotalBytes)) · \(orchestrator.activeSessionName ?? selectedConfig.gpuType.rawValue)",
                            progress: nil,
                            tint: LiquidGlassPalette.cyanAccent
                        )

                        telemetryMetricTile(
                            title: AppStrings.text(.telemetryVRAMLabel, language: language),
                            value: LiquidGlassFormatters.formatPercent(telemetry.vramUsageRatio),
                            detail: "\(LiquidGlassFormatters.formatGB(telemetry.vramUsedBytes)) / \(LiquidGlassFormatters.formatGB(telemetry.vramTotalBytes))",
                            progress: telemetry.vramUsageRatio,
                            tint: telemetry.vramUsageRatio > 0.90 ? LiquidGlassPalette.redAccent : LiquidGlassPalette.emeraldAccent
                        )

                        telemetryMetricTile(
                            title: AppStrings.text(.telemetryRAMLabel, language: language),
                            value: LiquidGlassFormatters.formatPercent(telemetry.ramUsageRatio),
                            detail: "\(LiquidGlassFormatters.formatGB(telemetry.ramUsedBytes)) / \(LiquidGlassFormatters.formatGB(telemetry.ramTotalBytes))",
                            progress: telemetry.ramUsageRatio,
                            tint: LiquidGlassPalette.indigoAccent
                        )

                        telemetryMetricTile(
                            title: AppStrings.text(.telemetryQueueLabel, language: language),
                            value: telemetry.hasActiveQueueWork
                                ? "\(telemetry.queueRunningCount) / \(telemetry.queuePendingCount)"
                                : AppStrings.text(.telemetryQueueIdle, language: language),
                            detail: "\(AppStrings.text(.telemetryIdleLabel, language: language)): \(idleValue)",
                            progress: nil,
                            tint: telemetry.hasActiveQueueWork ? LiquidGlassPalette.amberAccent : LiquidGlassPalette.slateAccent
                        )
                    }

                    if orchestrator.authStatus.isSignedIn || orchestrator.computeUsage != nil {
                        computeUnitsTile
                    }
                }
            }

            if orchestrator.telemetry == nil && canShowTelemetry {
                Text(AppStrings.text(.telemetryWaitingData, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }
        }
        .padding(16)
        .elevatedCard(cornerRadius: 16, tint: LiquidGlassPalette.emeraldAccent)
    }

    private var computeUnitsTile: some View {
        let usage = orchestrator.computeUsage
        let isLowBalance = (usage?.balance ?? .infinity) < 10.0
        let tileTint = isLowBalance ? LiquidGlassPalette.amberAccent : LiquidGlassPalette.cyanAccent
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
            tint: tileTint,
            valueColor: isLowBalance ? LiquidGlassPalette.amberAccent : LiquidGlassPalette.textPrimary
        )
    }

    private func telemetryMetricTile(
        title: String,
        value: String,
        detail: String,
        progress: Double?,
        tint: Color,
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
                ProgressView(value: progress)
                    .tint(tint)
                    .controlSize(.small)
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

    // MARK: - Recent Logs Strip

    private var recentLogsPreviewCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Label(
                    AppStrings.text(.logConsoleTitle, language: language),
                    systemImage: "terminal"
                )
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                Text("\(orchestrator.logs.count)")
                    .font(.system(size: 10.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Color.white.opacity(0.06), in: Capsule())

                Spacer()

                Button {
                    controller.selectedSection = .logs
                } label: {
                    Text(AppStrings.text(.logConsoleShow, language: language))
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.cyanAccent)
            }

            ForEach(Array(orchestrator.logs.suffix(5).enumerated()), id: \.offset) { _, line in
                Text(line)
                    .font(.system(size: 11, design: .monospaced))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .lineLimit(1)
                    .truncationMode(.tail)
            }
        }
        .padding(14)
        .elevatedCard(cornerRadius: 14)
    }
}

#if DEBUG
#Preview("Dashboard Overview") {
    let controller = AppController(
        orchestrator: ColabOrchestrator(
            settings: .default,
            autoOpenBrowserOnReady: false
        )
    )
    return DashboardView(
        controller: controller,
        orchestrator: controller.orchestrator
    )
    .frame(width: 1180, height: 780)
    .preferredColorScheme(.dark)
}
#endif
