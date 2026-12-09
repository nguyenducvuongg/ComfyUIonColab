import AppKit
import ComfyColabCore
import SwiftUI

struct DashboardView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator
    @ObservedObject var updateService: AppUpdateService

    @Environment(\.openWindow) private var openWindow
    @State private var selectedConfig: GPUConfig = .default
    @State private var activeAuthPrompt: AuthPromptPresentation?
    @State private var isShowingModelDownloader: Bool = false
    @State private var isShowingPhoneVCamQR: Bool = false
    @State private var isCheckingSessions: Bool = false
    @State private var isConfirmingStopAll: Bool = false
    @AppStorage("com.comfycolab.workspaceToolbarCollapsed") private var isWorkspaceToolbarCollapsed: Bool = false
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
            dashboardToolbarContent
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
        .sheet(isPresented: $isShowingPhoneVCamQR) {
            if let tsURL = orchestrator.tailscaleURL {
                PhoneVCamQRSheet(
                    tailscaleURL: tsURL,
                    language: language,
                    isComfyReelEnabled: orchestrator.settings.installComfyReel
                )
            }
        }
        .sheet(isPresented: $controller.isShowingUpdateSheet) {
            UpdateSheet(
                controller: controller,
                orchestrator: orchestrator,
                updateService: updateService
            )
        }
        .stopAllSessionsAlert(
            isPresented: $isConfirmingStopAll,
            orchestrator: orchestrator,
            language: language
        )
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
        ScrollView {
            VStack(spacing: 4) {
                ForEach(DashboardSection.allCases) { section in
                    let isSelected = controller.selectedSection == section
                    Button {
                        controller.selectedSection = section
                    } label: {
                        sidebarRow(for: section)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 7)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .fill(isSelected ? Color.white.opacity(0.08) : Color.clear)
                            )
                            .overlay(alignment: .leading) {
                                if isSelected {
                                    RoundedRectangle(cornerRadius: 1.5, style: .continuous)
                                        .fill(LiquidGlassPalette.cyanAccent)
                                        .frame(width: 2.5, height: 16)
                                        .padding(.leading, 3)
                                }
                            }
                            .overlay(
                                RoundedRectangle(cornerRadius: 8, style: .continuous)
                                    .strokeBorder(
                                        isSelected ? LiquidGlassPalette.cyanAccent.opacity(0.28) : Color.clear,
                                        lineWidth: 1
                                    )
                            )
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? [.isSelected] : [])
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
        }
        .scrollContentBackground(.hidden)
        .background(LiquidGlassPalette.obsidianMid)
        .navigationSplitViewColumnWidth(min: 244, ideal: 256, max: 284)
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

                    Text(orchestrator.computeUsage?.formattedCompactSummary ?? "v\(AppUpdateService.currentBundleVersionString)")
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
                        ? Color.white
                        : LiquidGlassPalette.textSecondary
                )
                .frame(width: 18)

            Text(section.title(language: language))
                .font(.system(size: 13, weight: controller.selectedSection == section ? .semibold : .regular))
                .foregroundStyle(LiquidGlassPalette.textPrimary)
                .lineLimit(1)
                .layoutPriority(1)

            Spacer(minLength: 4)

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
                    FLXBadge("\(orchestrator.logs.count)", variant: .secondary)
                        .monospacedDigit()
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
                        FLXProgressView()
                            .controlSize(.mini)
                    } else if let email = orchestrator.authStatus.email {
                        FLXAvatar(size: .small) {
                            FLXAvatarFallback(email.emailInitials)
                        }
                    } else {
                        Circle()
                            .fill(LiquidGlassPalette.amberAccent)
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

            if let release = updateService.availableRelease {
                Button {
                    controller.openUpdateChecker(triggerCheck: false)
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "arrow.down.circle.fill")
                            .font(.system(size: 12.5))
                            .foregroundStyle(LiquidGlassPalette.cyanAccent)
                        Text("\(AppStrings.text(.updateBadgeShort, language: language)) v\(release.version.description)")
                            .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 10)
                    .padding(.vertical, 6)
                    .background(
                        Color.white.opacity(0.08),
                        in: RoundedRectangle(cornerRadius: 8, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 8, style: .continuous)
                            .strokeBorder(Color.white.opacity(0.20), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
            }

            SettingsLink {
                HStack(spacing: 8) {
                    Image(systemName: "gearshape")
                        .font(.system(size: 12.5))
                    Text(AppStrings.text(.menuBarSettingsButton, language: language))
                        .flxFont(.subheadline)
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

    @ToolbarContentBuilder
    private var dashboardToolbarContent: some ToolbarContent {
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            ToolbarItem(placement: .navigation) {
                toolbarStatusCluster
            }
            .sharedBackgroundVisibility(.hidden)

            ToolbarItemGroup(placement: .primaryAction) {
                toolbarPrimaryActions
            }
            .sharedBackgroundVisibility(.hidden)
        } else {
            ToolbarItem(placement: .navigation) {
                toolbarStatusCluster
            }
            ToolbarItemGroup(placement: .primaryAction) {
                toolbarPrimaryActions
            }
        }
        #else
        ToolbarItem(placement: .navigation) {
            toolbarStatusCluster
        }
        ToolbarItemGroup(placement: .primaryAction) {
            toolbarPrimaryActions
        }
        #endif
    }

    private var toolbarStatusCluster: some View {
        let pillSurface = Color(red: 0.043, green: 0.059, blue: 0.078)
        let strokeColor = Color.white.opacity(0.11)

        return HStack(spacing: 10) {
            HStack(spacing: 6) {
                Circle()
                    .fill(orchestrator.state.accentColor)
                    .frame(width: 7, height: 7)

                Text(orchestrator.state.localizedStatusTitle(language: language))
                    .font(.system(size: 11.5, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                    .lineLimit(1)
            }

            if let usage = orchestrator.computeUsage {
                Rectangle()
                    .fill(Color.white.opacity(0.14))
                    .frame(width: 1, height: 12)

                Button {
                    controller.selectedSection = .account
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(
                                usage.balance < 10.0
                                    ? LiquidGlassPalette.amberAccent
                                    : LiquidGlassPalette.cyanAccent
                            )

                        Text(usage.formattedCompactSummary)
                            .font(.system(size: 11.5, weight: .medium).monospacedDigit())
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                            .lineLimit(1)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .help(AppStrings.text(.telemetryComputeUnitsLabel, language: language))
            }
        }
        .fixedSize()
        .frame(height: 28)
        .padding(.horizontal, 12)
        .background(pillSurface, in: Capsule(style: .continuous))
        .overlay(
            Capsule(style: .continuous)
                .strokeBorder(strokeColor, lineWidth: 1)
        )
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
        let pillSurface = Color(red: 0.043, green: 0.059, blue: 0.078)
        let subtleBorder = Color.white.opacity(0.11)

        return HStack(spacing: 6) {
            if controller.selectedSection == .workspace && orchestrator.activeLocalURL != nil {
                Button {
                    withAnimation(.easeInOut(duration: 0.16)) {
                        isWorkspaceToolbarCollapsed.toggle()
                    }
                } label: {
                    Image(systemName: isWorkspaceToolbarCollapsed ? "chevron.down" : "chevron.up")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(
                            isWorkspaceToolbarCollapsed
                                ? LiquidGlassPalette.cyanAccent
                                : LiquidGlassPalette.textSecondary
                        )
                        .frame(width: 28, height: 28)
                        .background(pillSurface, in: Capsule(style: .continuous))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(
                                    isWorkspaceToolbarCollapsed
                                        ? LiquidGlassPalette.cyanAccent.opacity(0.45)
                                        : subtleBorder,
                                    lineWidth: 1
                                )
                        )
                }
                .buttonStyle(.plain)
                .fixedSize()
                .keyboardShortcut("b", modifiers: [.command, .shift])
                .help(
                    AppStrings.text(
                        isWorkspaceToolbarCollapsed ? .workspaceShowToolbarButton : .workspaceHideToolbarButton,
                        language: language
                    )
                )
                .accessibilityLabel(
                    AppStrings.text(
                        isWorkspaceToolbarCollapsed ? .workspaceShowToolbarButton : .workspaceHideToolbarButton,
                        language: language
                    )
                )
            }

            if case .ready = orchestrator.state {
                Button {
                    isShowingModelDownloader = true
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "arrow.down.to.line")
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(LiquidGlassPalette.cyanAccent)
                        Text(AppStrings.text(.toolbarModelsShort, language: language))
                            .font(.system(size: 11.5, weight: .semibold))
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                            .lineLimit(1)
                    }
                    .frame(height: 28)
                    .padding(.horizontal, 10)
                    .background(pillSurface, in: Capsule(style: .continuous))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(subtleBorder, lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .fixedSize()
                .help(AppStrings.text(.downloaderButton, language: language))
            }

            if isSessionBusy || orchestrator.canForceStopRemoteRuntime {
                Button {
                    Task { await orchestrator.stopSession() }
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "stop.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(LiquidGlassPalette.redAccent)
                        Text(
                            AppStrings.text(
                                orchestrator.canForceStopRemoteRuntime ? .forceStopButton : .stopGPUButton,
                                language: language
                            )
                        )
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)
                        .lineLimit(1)
                    }
                    .frame(height: 28)
                    .padding(.horizontal, 10)
                    .background(Color(red: 0.13, green: 0.04, blue: 0.05), in: Capsule(style: .continuous))
                    .overlay(
                        Capsule(style: .continuous)
                            .strokeBorder(LiquidGlassPalette.redAccent.opacity(0.45), lineWidth: 1)
                    )
                }
                .buttonStyle(.plain)
                .fixedSize()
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
                .frame(height: 28)
                .padding(.horizontal, 10)
                .background(Color(red: 0.043, green: 0.059, blue: 0.078), in: Capsule(style: .continuous))
                .overlay(
                    Capsule(style: .continuous)
                        .strokeBorder(Color.white.opacity(0.11), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .fixedSize()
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
                    isComfyReelEnabled: orchestrator.settings.installComfyReel,
                    tailscaleURL: orchestrator.tailscaleURL,
                    preferTailscaleDirect: orchestrator.settings.preferTailscaleWorkspaceURL,
                    reconnectAttempt: activeReconnectAttempt,
                    isToolbarCollapsed: $isWorkspaceToolbarCollapsed,
                    onOpenExternalBrowser: {
                        orchestrator.openComfyUIInBrowser()
                    },
                    onPopOutComfyReel: {
                        openWindow(id: "comfyreel")
                    },
                    onShowPhoneVCamQR: orchestrator.tailscaleURL == nil ? nil : {
                        isShowingPhoneVCamQR = true
                    }
                )
                .opacity(controller.selectedSection == .workspace ? 1 : 0)
                .allowsHitTesting(controller.selectedSection == .workspace)
                .accessibilityHidden(controller.selectedSection != .workspace)
            }
        }
    }

    private var workspaceEmptyState: some View {
        FLXCard {
            FLXEmpty {
                FLXEmptyHeader {
                    FLXEmptyMedia(variant: .icon) {
                        Image(systemName: "macwindow.badge.plus")
                    }
                    FLXEmptyTitle(AppStrings.text(.workspaceTitle, language: language))
                    FLXEmptyDescription(AppStrings.text(.workspaceWaitingSubtitle, language: language))
                }
                FLXEmptyContent {
                    FLXButton(AppStrings.text(.navOverview, language: language), variant: .primary) {
                        controller.selectedSection = .overview
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.cyanAccent, padding: 24))
        .frame(maxWidth: 460)
        .padding(32)
    }

    // MARK: - Studio Overview

    private var overviewContent: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                heroBannerCard

                if let verification = orchestrator.lastStopVerification, !isSessionBusy {
                    StopVerificationBannerCard(
                        result: verification,
                        language: language,
                        isBusy: isSessionBusy || isStoppingExistingSession || orchestrator.isStoppingAllSessions || isCheckingSessions,
                        onVerify: {
                            Task {
                                isCheckingSessions = true
                                await orchestrator.verifyNoActiveSessions()
                                isCheckingSessions = false
                            }
                        },
                        onStopAll: { isConfirmingStopAll = true },
                        onDismiss: { orchestrator.dismissStopVerification() }
                    )
                }

                let hasAssignments = (orchestrator.computeUsage?.activeAssignments ?? 0) > 0
                if (!orchestrator.existingSessions.isEmpty || hasAssignments) && !isSessionBusy {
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
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: orchestrator.state.accentColor, padding: 20, spacing: 14))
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
                    FLXButton(
                        AppStrings.text(.openComfyUIButton, language: language),
                        systemImage: "arrow.up.forward.app.fill",
                        variant: .primary
                    ) {
                        controller.openComfyUI()
                    }

                    FLXButton(
                        AppStrings.text(.downloaderButton, language: language),
                        systemImage: "arrow.down.to.line.compact",
                        variant: .secondary
                    ) {
                        isShowingModelDownloader = true
                    }

                    if orchestrator.tailscaleURL != nil {
                        FLXButton(
                            AppStrings.text(.phoneVCamButton, language: language),
                            systemImage: "qrcode",
                            variant: .secondary
                        ) {
                            isShowingPhoneVCamQR = true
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
                        isConfirmingStopAll = true
                    }
                    .controlSize(.small)
                    .disabled(orchestrator.isStoppingAllSessions)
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
                    return .startGPUButton
                }()

                FLXButton(
                    AppStrings.text(actionKey, language: language),
                    systemImage: "play.fill",
                    variant: .primary
                ) {
                    Task { await orchestrator.startSession(gpu: selectedConfig) }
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

    // MARK: - Re-attach Banner

    private var reattachBannerCard: some View {
        let activeAssignmentsCount = orchestrator.computeUsage?.activeAssignments ?? 0
        let anyKillInFlight = isStoppingExistingSession || orchestrator.isStoppingAllSessions

        return FLXCard {
            VStack(alignment: .leading, spacing: 10) {
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Label(
                            AppStrings.text(.reattachBannerTitle, language: language),
                            systemImage: "link.circle.fill"
                        )
                        .flxFont(.headline, weight: .semibold)
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                        Text(AppStrings.text(.reattachBannerSubtitle, language: language))
                            .flxFont(.footnote)
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                    }

                    Spacer()

                    FLXButton(variant: .outline) {
                        Task {
                            isCheckingSessions = true
                            await orchestrator.verifyNoActiveSessions()
                            isCheckingSessions = false
                        }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .controlSize(.small)
                    .disabled(isCheckingSessions || anyKillInFlight)
                    .accessibilityLabel(AppStrings.text(.reattachCheckButton, language: language))

                    FLXButton(
                        AppStrings.text(.stopAllSessionsButton, language: language),
                        systemImage: "trash.circle.fill",
                        role: .destructive,
                        variant: .outline
                    ) {
                        isConfirmingStopAll = true
                    }
                    .controlSize(.small)
                    .disabled(anyKillInFlight || isCheckingSessions)
                }

                if orchestrator.existingSessions.isEmpty && activeAssignmentsCount > 0 {
                    UnlistedAssignmentsCallout(language: language)
                } else {
                    FLXItemGroup {
                        ForEach(orchestrator.existingSessions) { record in
                            RemoteSessionItemRow(
                                record: record,
                                language: language,
                                disableActions: anyKillInFlight || isCheckingSessions,
                                isStoppingThis: orchestrator.stoppingExistingSessionID == record.id,
                                onReattach: {
                                    Task { await orchestrator.reattachSession(record) }
                                },
                                onStop: {
                                    Task { await orchestrator.stopExistingSession(record) }
                                }
                            )
                        }
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.cyanAccent, padding: 16))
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

        return FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text(AppStrings.text(.progressStepsTitle, language: language))
                        .flxFont(.headline, weight: .semibold)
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
                    FLXProgressView(value: progress, variant: .primary)
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: orchestrator.state.accentColor, padding: 16))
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
        return FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(
                        AppStrings.text(.gpuSectionTitle, language: language),
                        systemImage: "cpu.fill"
                    )
                    .flxFont(.headline, weight: .semibold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer()

                    if orchestrator.existingSessions.isEmpty && !isSessionBusy {
                        FLXButton(variant: .outline) {
                            Task {
                                isCheckingSessions = true
                                await orchestrator.verifyNoActiveSessions()
                                isCheckingSessions = false
                            }
                        } label: {
                            HStack(spacing: 4) {
                                if isCheckingSessions {
                                    FLXProgressView().controlSize(.mini)
                                } else {
                                    Image(systemName: "magnifyingglass")
                                }
                                Text(AppStrings.text(.reattachCheckButton, language: language))
                            }
                        }
                        .controlSize(.small)
                        .disabled(isCheckingSessions || isStoppingExistingSession || orchestrator.isStoppingAllSessions)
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
                                    FLXBadge(gpu.vramSpecBadge, variant: isSelected ? .primary : .secondary)
                                        .monospacedDigit()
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
                                isSelected
                                    ? LiquidGlassPalette.cyanAccent.opacity(0.08)
                                    : Color.white.opacity(0.03),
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

                FLXToggle(
                    AppStrings.text(.highMemToggle, language: language),
                    isOn: $selectedConfig.highMem
                )
                .disabled(isSessionBusy)

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }

    private var runtimePreferencesCard: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: 14) {
                Label(
                    AppStrings.text(.settingsAppSectionTitle, language: language),
                    systemImage: "slider.horizontal.3"
                )
                .flxFont(.headline, weight: .semibold)
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                FLXFieldLabel(AppStrings.text(.openModeLabel, language: language)) {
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
                }

                FLXFieldLabel(AppStrings.text(.idleWatchdogLabel, language: language)) {
                    HStack(spacing: 6) {
                        ForEach([0, 10, 20, 30, 60], id: \.self) { preset in
                            let label = preset == 0
                                ? AppStrings.text(.idleWatchdogDisabled, language: language)
                                : "\(preset) \(AppStrings.text(.minutesUnit, language: language))"
                            FLXButton(
                                label,
                                variant: orchestrator.settings.idleStopMinutes == preset ? .primary : .secondary
                            ) {
                                var updated = orchestrator.settings
                                updated.idleStopMinutes = preset
                                controller.persistSettings(updated)
                            }
                            .controlSize(.small)
                            .monospacedDigit()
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
                    }
                    .buttonStyle(FLXButtonStyle(variant: .outline))
                    .controlSize(.small)
                }

                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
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

    private func telemetryMetricTile(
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

    // MARK: - Recent Logs Strip

    private var recentLogsPreviewCard: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: 8) {
                HStack {
                    Label(
                        AppStrings.text(.logConsoleTitle, language: language),
                        systemImage: "terminal"
                    )
                    .flxFont(.subheadline, weight: .semibold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    FLXBadge("\(orchestrator.logs.count)", variant: .secondary)
                        .monospacedDigit()

                    Spacer()

                    FLXButton(AppStrings.text(.logConsoleShow, language: language), variant: .outline) {
                        controller.selectedSection = .logs
                    }
                    .controlSize(.small)
                }

                ForEach(Array(orchestrator.logs.suffix(5).enumerated()), id: \.offset) { _, line in
                    Text(line)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.tail)
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 14, spacing: 8))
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
        orchestrator: controller.orchestrator,
        updateService: controller.updateService
    )
    .frame(width: 1180, height: 780)
    .flxTheme(.comfyColab)
    .preferredColorScheme(.dark)
}
#endif
