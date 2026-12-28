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
    @State private var cleanupPreviewResult: StorageCleanupResult?
    @State private var isConfirmingCleanup: Bool = false
    @State private var isWorkspaceDriveDrawerOpen: Bool = false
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

    private var isSessionReady: Bool {
        if case .ready = orchestrator.state { return true }
        return false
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

    private var reportHasColabBinary: Bool {
        orchestrator.preFlightReport?.colabBinaryURL != nil
    }

    private var effectiveGPUConfig: GPUConfig {
        (isSessionBusy || orchestrator.hasActiveRemoteRuntime) ? orchestrator.activeGPUConfig : selectedConfig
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
        .onChange(of: orchestrator.activeGPUConfig) { _, nextConfig in
            if orchestrator.state.isActiveSession || orchestrator.hasActiveRemoteRuntime {
                selectedConfig = nextConfig
            }
        }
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
        .alert(
            AppStrings.text(.storageCleanupConfirmTitle, language: language),
            isPresented: $isConfirmingCleanup
        ) {
            Button(AppStrings.text(.cancelButton, language: language), role: .cancel) {
                cleanupPreviewResult = nil
            }
            Button(AppStrings.text(.storageCleanupConfirmAction, language: language)) {
                cleanupPreviewResult = nil
                Task { _ = try? await orchestrator.runStorageCleanup(dryRun: false) }
            }
        } message: {
            if let preview = cleanupPreviewResult {
                let mb = Double(preview.freedBytes) / 1_048_576.0
                Text(
                    language == .vi
                        ? String(format: "Tìm thấy %d tệp rác/cache (%.1f MB). Dữ liệu models và workflows được giữ nguyên.", preview.removedCount, mb)
                        : String(format: "Found %d junk/cache item(s) (%.1f MB). Models and workflows are untouched.", preview.removedCount, mb)
                )
            }
        }
        .onAppear {
            syncAuthPrompt(for: orchestrator.state)
        }
        .onChange(of: orchestrator.state) { _, newState in
            syncAuthPrompt(for: newState)
            if case .ready = newState {
                isWorkspaceDriveDrawerOpen = orchestrator.activeSessionMode.isTraining
                if orchestrator.settings.openMode == .embeddedWebView {
                    controller.selectedSection = .workspace
                }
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

            case .drive:
                if orchestrator.driveFileService.isConnected {
                    Circle()
                        .fill(LiquidGlassPalette.cyanAccent)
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

            if case .ready = orchestrator.state, !orchestrator.activeSessionMode.isTraining {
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
                case .drive:
                    DriveExplorerView(
                        driveService: orchestrator.driveFileService,
                        driveRootPath: orchestrator.settings.driveDataPath,
                        language: language,
                        onOpenOverview: { controller.selectedSection = .overview },
                        onSelectAsTrainingDataset: { relPath in
                            orchestrator.updateTrainingDatasetPath(relPath)
                            controller.selectedSection = .overview
                        },
                        initialFocusPath: orchestrator.activeSessionMode.isTraining
                            ? (orchestrator.activeSessionMode.trainingConfig?.datasetRelativePath ?? "training/datasets")
                            : nil,
                        defaultTriggerWord: orchestrator.selectedSessionMode.trainingConfig?.triggerWord
                            ?? orchestrator.activeSessionMode.trainingConfig?.triggerWord
                            ?? "",
                        isTrainingMode: orchestrator.activeSessionMode.isTraining || orchestrator.selectedSessionMode.isTraining
                    )
                case .account:
                    AccountSetupView(controller: controller, orchestrator: orchestrator)
                case .logs:
                    LogConsoleView(orchestrator: orchestrator)
                        .padding(20)
                case .workspace:
                    if orchestrator.activeSessionMode.isTraining, orchestrator.trainingStudioPhase != .inactive {
                        TrainingStudioView(
                            controller: controller,
                            orchestrator: orchestrator,
                            language: language,
                            selectedGPU: effectiveGPUConfig.gpuType
                        )
                    } else if orchestrator.activeLocalURL == nil {
                        workspaceEmptyState
                    } else {
                        Color.clear
                    }
                }
            }

            if let localURL = orchestrator.activeLocalURL, !orchestrator.activeSessionMode.isTraining {
                HStack(spacing: 0) {
                    ComfyWebView(
                        url: localURL,
                        language: language,
                        accentColor: orchestrator.state.accentColor,
                        isWorkspaceActive: controller.selectedSection == .workspace,
                        isComfyReelEnabled: orchestrator.settings.installComfyReel,
                        sessionMode: orchestrator.activeSessionMode,
                        tailscaleURL: orchestrator.tailscaleURL,
                        preferTailscaleDirect: orchestrator.settings.preferTailscaleWorkspaceURL,
                        reconnectAttempt: activeReconnectAttempt,
                        isToolbarCollapsed: $isWorkspaceToolbarCollapsed,
                        isDriveDrawerOpen: isWorkspaceDriveDrawerOpen,
                        onOpenExternalBrowser: {
                            orchestrator.openComfyUIInBrowser()
                        },
                        onPopOutComfyReel: {
                            openWindow(id: "comfyreel")
                        },
                        onShowPhoneVCamQR: orchestrator.tailscaleURL == nil ? nil : {
                            isShowingPhoneVCamQR = true
                        },
                        onOpenDriveExplorer: {
                            controller.selectedSection = .drive
                        },
                        onToggleDriveDrawer: {
                            withAnimation(.easeInOut(duration: 0.18)) {
                                isWorkspaceDriveDrawerOpen.toggle()
                            }
                        }
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)

                    if isWorkspaceDriveDrawerOpen {
                        DriveExplorerView(
                            driveService: orchestrator.driveFileService,
                            driveRootPath: orchestrator.settings.driveDataPath,
                            language: language,
                            onOpenOverview: { controller.selectedSection = .overview },
                            onSelectAsTrainingDataset: { relPath in
                                orchestrator.updateTrainingDatasetPath(relPath)
                            },
                            compactMode: true,
                            initialFocusPath: orchestrator.activeSessionMode.trainingConfig?.datasetRelativePath
                                ?? "training/datasets",
                            defaultTriggerWord: orchestrator.activeSessionMode.trainingConfig?.triggerWord ?? "",
                            isTrainingMode: orchestrator.activeSessionMode.isTraining
                        )
                        .frame(minWidth: 340, idealWidth: 400, maxWidth: 460)
                        .transition(.move(edge: .trailing).combined(with: .opacity))
                    }
                }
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
                OverviewHeroCard(
                    controller: controller,
                    orchestrator: orchestrator,
                    selectedConfig: $selectedConfig,
                    language: language,
                    isPreFlightReady: isPreFlightReady,
                    isSessionBusy: isSessionBusy,
                    isStoppingAllSessions: orchestrator.isStoppingAllSessions,
                    reportHasColabBinary: reportHasColabBinary,
                    onShowModelDownloader: { isShowingModelDownloader = true },
                    onShowPhoneVCamQR: { isShowingPhoneVCamQR = true },
                    onConfirmStopAll: { isConfirmingStopAll = true }
                )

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
                    ReattachBannerCard(
                        orchestrator: orchestrator,
                        language: language,
                        isCheckingSessions: $isCheckingSessions,
                        isStoppingExistingSession: isStoppingExistingSession,
                        onConfirmStopAll: { isConfirmingStopAll = true }
                    )
                }

                if isSessionBusy || orchestrator.state == .stopping || orchestrator.lastTotalBootSeconds != nil {
                    ProgressTrackerCard(
                        state: orchestrator.state,
                        stageTimings: orchestrator.bootStageTimings,
                        totalBootSeconds: orchestrator.lastTotalBootSeconds,
                        language: language
                    )
                }

                SessionModeCard(
                    controller: controller,
                    orchestrator: orchestrator,
                    selectedGPU: effectiveGPUConfig.gpuType,
                    language: language,
                    isSessionBusy: isSessionBusy
                )

                Grid(alignment: .topLeading, horizontalSpacing: 16, verticalSpacing: 16) {
                    GridRow {
                        GPUConfigCard(
                            orchestrator: orchestrator,
                            selectedConfig: $selectedConfig,
                            language: language,
                            isSessionBusy: isSessionBusy,
                            isCheckingSessions: $isCheckingSessions,
                            isStoppingExistingSession: isStoppingExistingSession
                        )
                        RuntimePreferencesCard(
                            controller: controller,
                            orchestrator: orchestrator,
                            selectedGPU: effectiveGPUConfig.gpuType,
                            language: language,
                            isSessionBusy: isSessionBusy
                        )
                    }
                }

                OptimizationAdvisorCard(
                    controller: controller,
                    orchestrator: orchestrator,
                    selectedConfig: $selectedConfig,
                    language: language,
                    isSessionBusy: isSessionBusy,
                    isSessionReady: isSessionReady,
                    onTriggerCleanup: triggerStorageCleanupPreview
                )

                if canShowTelemetry || orchestrator.computeUsage != nil || orchestrator.authStatus.isSignedIn {
                    TelemetryStripCard(
                        controller: controller,
                        orchestrator: orchestrator,
                        selectedConfig: effectiveGPUConfig,
                        language: language,
                        canShowTelemetry: canShowTelemetry,
                        isSessionReady: isSessionReady,
                        onTriggerCleanup: triggerStorageCleanupPreview
                    )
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

    private func triggerStorageCleanupPreview() {
        Task {
            if let preview = try? await orchestrator.runStorageCleanup(dryRun: true) {
                cleanupPreviewResult = preview
                isConfirmingCleanup = true
            }
        }
    }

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
