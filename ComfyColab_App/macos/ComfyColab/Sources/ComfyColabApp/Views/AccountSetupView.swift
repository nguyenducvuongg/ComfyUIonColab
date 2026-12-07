import ComfyColabCore
import SwiftUI

struct AccountSetupView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator

    @State private var isCheckingSessions = false

    private var language: AppLanguage {
        orchestrator.settings.language
    }

    private var report: PreFlightReport {
        orchestrator.preFlightReport ?? controller.preFlightService.inspectEnvironment()
    }

    private var isBusyWithRuntime: Bool {
        orchestrator.state.isActiveSession ||
            orchestrator.state == .preFlight ||
            orchestrator.canForceStopRemoteRuntime
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                googleAccountCard
                savedAccountsCard
                preFlightCard
                activeSessionsCard
            }
            .frame(maxWidth: 960, alignment: .leading)
            .padding(24)
            .frame(maxWidth: .infinity, alignment: .center)
        }
    }

    // MARK: - 1. Google Colab Account Card

    private var googleAccountCard: some View {
        let tint = authTintColor
        return VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Label(
                        AppStrings.text(.accountSectionTitle, language: language),
                        systemImage: "person.crop.circle.badge.checkmark"
                    )
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Text(AppStrings.text(.accountSectionSubtitle, language: language))
                        .font(.system(size: 12.5))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                }

                Spacer()

                authStatusBadge
            }

            Divider()
                .overlay(LiquidGlassPalette.borderSubtle)

            authDetailBody

            HStack(spacing: 10) {
                if orchestrator.isSigningIn {
                    Button {
                        Task { await orchestrator.cancelColabSignIn() }
                    } label: {
                        Label(
                            AppStrings.text(.accountCancelSignInButton, language: language),
                            systemImage: "xmark.circle"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                } else if orchestrator.authStatus.isSignedIn {
                    Button {
                        Task { await orchestrator.refreshAuthStatus() }
                    } label: {
                        Label(
                            AppStrings.text(.accountRefreshButton, language: language),
                            systemImage: "arrow.clockwise"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.cyanAccent)

                    Button {
                        Task { await orchestrator.addAnotherAccount() }
                    } label: {
                        Label(
                            AppStrings.text(.accountAddAnotherButton, language: language),
                            systemImage: "person.badge.plus"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.indigoAccent)
                    .disabled(isBusyWithRuntime || orchestrator.isSwitchingAccount || report.colabBinaryURL == nil)

                    Spacer()

                    Button {
                        Task { await orchestrator.signOutOfColab() }
                    } label: {
                        Label(
                            AppStrings.text(.accountSignOutButton, language: language),
                            systemImage: "rectangle.portrait.and.arrow.right"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                    .disabled(isBusyWithRuntime || orchestrator.isSwitchingAccount)
                } else {
                    Button {
                        Task { await orchestrator.signInToColab() }
                    } label: {
                        Label(
                            AppStrings.text(.accountSignInButton, language: language),
                            systemImage: "person.badge.key.fill"
                        )
                    }
                    .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.indigoAccent)
                    .disabled(report.colabBinaryURL == nil || isBusyWithRuntime)

                    Button {
                        Task { await orchestrator.refreshAuthStatus() }
                    } label: {
                        Label(
                            AppStrings.text(.accountRefreshButton, language: language),
                            systemImage: "arrow.clockwise"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.cyanAccent)
                }
            }
        }
        .padding(18)
        .elevatedCard(cornerRadius: 16, tint: tint)
    }

    private var authTintColor: Color {
        switch orchestrator.authStatus {
        case .signedIn:
            return LiquidGlassPalette.emeraldAccent
        case .checking:
            return LiquidGlassPalette.cyanAccent
        case .signedOut, .unknown:
            return LiquidGlassPalette.amberAccent
        case .error:
            return LiquidGlassPalette.redAccent
        }
    }

    private var authStatusBadge: some View {
        let title: String
        let symbol: String
        switch orchestrator.authStatus {
        case .signedIn:
            title = AppStrings.text(.accountSignedInBadge, language: language)
            symbol = "checkmark.circle.fill"
        case .checking:
            title = AppStrings.text(.accountCheckingBadge, language: language)
            symbol = "hourglass"
        case .signedOut, .unknown:
            title = AppStrings.text(.accountSignedOutBadge, language: language)
            symbol = "exclamationmark.circle.fill"
        case .error:
            title = AppStrings.text(.statusError, language: language)
            symbol = "exclamationmark.triangle.fill"
        }

        return HStack(spacing: 6) {
            if case .checking = orchestrator.authStatus {
                ProgressView()
                    .controlSize(.mini)
            } else {
                Image(systemName: symbol)
                    .font(.system(size: 11.5, weight: .semibold))
            }
            Text(title)
                .font(.system(size: 11.5, weight: .semibold))
        }
        .foregroundStyle(authTintColor)
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .liquidGlassPill(tint: authTintColor)
    }

    @ViewBuilder
    private var authDetailBody: some View {
        switch orchestrator.authStatus {
        case .signedIn(let email, let provider, let expiresIn, let usageSummary):
            VStack(alignment: .leading, spacing: 8) {
                accountInfoRow(label: AppStrings.text(.accountEmailLabel, language: language), value: email)
                accountInfoRow(label: AppStrings.text(.accountProviderLabel, language: language), value: provider)
                if let expiresIn, !expiresIn.isEmpty {
                    accountInfoRow(label: AppStrings.text(.accountExpiryLabel, language: language), value: expiresIn)
                }
                if let usage = orchestrator.computeUsage {
                    accountInfoRow(
                        label: AppStrings.text(.telemetryComputeUnitsLabel, language: language),
                        value: LiquidGlassFormatters.formatComputeUnits(usage.balance)
                    )
                    accountInfoRow(
                        label: AppStrings.text(.telemetryBurnRateLabel, language: language),
                        value: LiquidGlassFormatters.formatBurnRate(usage.usageRatePerHour)
                    )
                    if let est = usage.estimatedHoursRemaining {
                        accountInfoRow(
                            label: AppStrings.text(.telemetryEstRemainingLabel, language: language),
                            value: String(format: "~%.1f h", est)
                        )
                    }
                    accountInfoRow(
                        label: AppStrings.text(.telemetryAssignmentsLabel, language: language),
                        value: "\(usage.activeAssignments)"
                    )
                } else if let usageSummary, !usageSummary.isEmpty {
                    accountInfoRow(label: AppStrings.text(.accountUsageLabel, language: language), value: usageSummary)
                }
            }

        case .checking:
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.small)
                Text(AppStrings.text(.accountCheckingBadge, language: language))
                    .font(.system(size: 12.5))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }

        case .error(let detail):
            VStack(alignment: .leading, spacing: 6) {
                Text(detail)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.redAccent)
                Text(AppStrings.text(.accountSignInCardNote, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }

        case .signedOut, .unknown:
            VStack(alignment: .leading, spacing: 6) {
                Text(AppStrings.text(.accountNotSignedInHint, language: language))
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.amberAccent)
                Text(AppStrings.text(.accountSignInCardNote, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }
        }
    }

    private func accountInfoRow(label: String, value: String) -> some View {
        HStack(spacing: 12) {
            Text(label)
                .font(.system(size: 12))
                .foregroundStyle(LiquidGlassPalette.textSecondary)
                .frame(width: 150, alignment: .leading)

            Text(value)
                .font(.system(size: 12.5, weight: .medium, design: .monospaced))
                .foregroundStyle(LiquidGlassPalette.textPrimary)
                .textSelection(.enabled)

            Spacer()
        }
    }

    // MARK: - 1b. Saved Accounts Vault (Swap Multi-Account)

    private var savedAccountsCard: some View {
        let canModifyAccounts = !isBusyWithRuntime && !orchestrator.isSigningIn && !orchestrator.isSwitchingAccount
        return VStack(alignment: .leading, spacing: 12) {
            HStack(alignment: .top, spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    Label(
                        AppStrings.text(.accountSavedListTitle, language: language),
                        systemImage: "person.2.circle.fill"
                    )
                    .font(.system(size: 15, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Text(AppStrings.text(.accountSavedListSubtitle, language: language))
                        .font(.system(size: 12))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                }

                Spacer()

                Button {
                    Task { await orchestrator.addAnotherAccount() }
                } label: {
                    Label(
                        AppStrings.text(.accountAddAnotherButton, language: language),
                        systemImage: "person.badge.plus"
                    )
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.indigoAccent)
                .disabled(!canModifyAccounts || report.colabBinaryURL == nil)
            }

            if orchestrator.isSwitchingAccount {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.small)
                    Text(AppStrings.text(.accountSwitchingStatus, language: language))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LiquidGlassPalette.cyanAccent)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LiquidGlassPalette.cyanAccent.opacity(0.08),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            }

            if let errorMessage = orchestrator.accountActionError, !errorMessage.isEmpty {
                HStack(spacing: 8) {
                    Image(systemName: "exclamationmark.triangle.fill")
                        .font(.system(size: 12.5))
                        .foregroundStyle(LiquidGlassPalette.redAccent)
                    Text(errorMessage)
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LiquidGlassPalette.redAccent)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LiquidGlassPalette.redAccent.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            }

            if orchestrator.savedAccounts.isEmpty {
                Text(AppStrings.text(.accountSavedEmptyHint, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .padding(.vertical, 4)
            } else {
                VStack(spacing: 8) {
                    ForEach(orchestrator.savedAccounts) { account in
                        let isActive = orchestrator.authStatus.email?
                            .caseInsensitiveCompare(account.email) == .orderedSame
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 3) {
                                HStack(spacing: 8) {
                                    Text(account.email)
                                        .font(.system(size: 13, weight: .semibold))
                                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                                    if isActive {
                                        Text(AppStrings.text(.accountActiveBadge, language: language))
                                            .font(.system(size: 10.5, weight: .semibold))
                                            .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                                            .padding(.horizontal, 8)
                                            .padding(.vertical, 2)
                                            .liquidGlassPill(tint: LiquidGlassPalette.emeraldAccent)
                                    }
                                }

                                HStack(spacing: 8) {
                                    if let balance = account.lastBalance {
                                        Text(LiquidGlassFormatters.formatComputeUnits(balance))
                                            .font(.system(size: 11, weight: .medium).monospacedDigit())
                                            .foregroundStyle(LiquidGlassPalette.cyanAccent)
                                    }
                                    if let rate = account.lastUsageRatePerHour {
                                        Text("· \(LiquidGlassFormatters.formatBurnRate(rate))")
                                            .font(.system(size: 11).monospacedDigit())
                                            .foregroundStyle(LiquidGlassPalette.textTertiary)
                                    }
                                    Text("· \(account.provider)")
                                        .font(.system(size: 11))
                                        .foregroundStyle(LiquidGlassPalette.textTertiary)
                                }
                            }

                            Spacer()

                            if !isActive {
                                Button {
                                    Task { await orchestrator.switchToAccount(account) }
                                } label: {
                                    Label(
                                        AppStrings.text(.accountSwitchButton, language: language),
                                        systemImage: "arrow.triangle.2.circlepath"
                                    )
                                }
                                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.cyanAccent)
                                .disabled(!canModifyAccounts)
                            }

                            Button {
                                Task { await orchestrator.removeSavedAccount(account) }
                            } label: {
                                Label(
                                    AppStrings.text(.accountRemoveButton, language: language),
                                    systemImage: "trash"
                                )
                            }
                            .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                            .disabled(
                                orchestrator.isSwitchingAccount ||
                                    (isActive && (isBusyWithRuntime || orchestrator.isSigningIn))
                            )
                        }
                        .padding(10)
                        .background(
                            Color.white.opacity(isActive ? 0.06 : 0.04),
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                    }
                }
            }
        }
        .padding(18)
        .elevatedCard(cornerRadius: 16, tint: LiquidGlassPalette.indigoAccent)
    }

    // MARK: - 2. Pre-Flight Environment Checks

    private var preFlightCard: some View {
        let cardTint = report.isReady ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.amberAccent
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    AppStrings.text(.preFlightTitle, language: language),
                    systemImage: report.isReady ? "checkmark.shield.fill" : "wrench.and.screwdriver.fill"
                )
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                Spacer()

                if !report.isReady {
                    Button {
                        runAutoFixEnvironment()
                    } label: {
                        HStack(spacing: 6) {
                            if controller.isRepairingPreFlight {
                                ProgressView().controlSize(.mini)
                            }
                            Text(
                                AppStrings.text(
                                    controller.isRepairingPreFlight ? .preFlightInstalling : .preFlightMissingAction,
                                    language: language
                                )
                            )
                        }
                    }
                    .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.amberAccent)
                    .disabled(controller.isRepairingPreFlight)
                } else {
                    Text(AppStrings.text(.preFlightReady, language: language))
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .liquidGlassPill(tint: LiquidGlassPalette.emeraldAccent)
                }

                Button {
                    orchestrator.refreshPreFlight()
                    Task { await orchestrator.refreshAuthStatus() }
                } label: {
                    Image(systemName: "arrow.clockwise")
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.slateAccent)
                .accessibilityLabel(AppStrings.text(.preFlightRefreshAction, language: language))
                .help(AppStrings.text(.preFlightRefreshAction, language: language))
            }

            Divider()
                .overlay(LiquidGlassPalette.borderSubtle)

            preFlightRow(
                isOK: report.colabBinaryURL != nil,
                title: AppStrings.text(.preFlightColabCLI, language: language),
                detail: report.colabBinaryURL?.path ?? report.uvBinaryURL.map { "uv: \($0.path)" },
                actionTitle: AppStrings.text(.preFlightInstallCLIShort, language: language),
                actionDisabled: controller.isRepairingPreFlight || report.uvBinaryURL == nil
            ) {
                Task {
                    await controller.installColabCLIOnly()
                    await orchestrator.refreshAuthStatus()
                }
            }

            preFlightRow(
                isOK: report.hasSSHKey,
                title: AppStrings.text(.preFlightSSHKey, language: language),
                detail: "~/.ssh/id_ed25519",
                actionTitle: AppStrings.text(.preFlightGenerateSSHKey, language: language),
                actionDisabled: controller.isRepairingPreFlight
            ) {
                controller.generateSSHKeyOnly()
            }

            preFlightRow(
                isOK: report.updateCheckDisabled,
                title: AppStrings.text(.preFlightCLISettings, language: language),
                detail: "~/.config/colab-cli/settings.json",
                actionTitle: AppStrings.text(.preFlightApplyCLISettings, language: language),
                actionDisabled: controller.isRepairingPreFlight
            ) {
                controller.applyCLISettingsOnly()
            }

            if let errorText = controller.preFlightActionError {
                Text(errorText)
                    .font(.system(size: 11.5, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.redAccent)
            }

            if report.colabBinaryURL == nil && report.uvBinaryURL == nil {
                Text(AppStrings.text(.preFlightUvMissingHint, language: language))
                    .font(.system(size: 11.5))
                    .foregroundStyle(LiquidGlassPalette.amberAccent)
            }
        }
        .padding(18)
        .elevatedCard(cornerRadius: 16, tint: cardTint)
    }

    private func preFlightRow(
        isOK: Bool,
        title: String,
        detail: String?,
        actionTitle: String,
        actionDisabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        HStack(spacing: 10) {
            Image(systemName: isOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                .font(.system(size: 14))
                .foregroundStyle(isOK ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.amberAccent)

            VStack(alignment: .leading, spacing: 1) {
                Text(title)
                    .font(.system(size: 12.5, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                if let detail {
                    Text(detail)
                        .font(.system(size: 11, design: .monospaced))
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

    // MARK: - 3. Active Remote Sessions

    private var activeSessionsCard: some View {
        let hasSessions = !orchestrator.existingSessions.isEmpty
        return VStack(alignment: .leading, spacing: 12) {
            HStack {
                Label(
                    AppStrings.text(.accountSessionsCardTitle, language: language),
                    systemImage: "server.rack"
                )
                .font(.system(size: 15, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

                Spacer()

                Button {
                    Task {
                        isCheckingSessions = true
                        await orchestrator.checkExistingSessions()
                        isCheckingSessions = false
                    }
                } label: {
                    HStack(spacing: 5) {
                        if isCheckingSessions {
                            ProgressView().controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.clockwise")
                        }
                        Text(AppStrings.text(.reattachCheckButton, language: language))
                    }
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.cyanAccent)
                .disabled(isCheckingSessions || orchestrator.stoppingExistingSessionID != nil)
            }

            Divider()
                .overlay(LiquidGlassPalette.borderSubtle)

            if !hasSessions {
                Text(AppStrings.text(.accountSessionsEmptyHint, language: language))
                    .font(.system(size: 12.5))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            } else {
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
                                .font(.system(size: 11.5))
                                .foregroundStyle(LiquidGlassPalette.textSecondary)
                        }

                        Spacer()

                        Button {
                            Task { await orchestrator.reattachSession(record) }
                        } label: {
                            Text(AppStrings.text(.reattachButton, language: language))
                        }
                        .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.cyanAccent)
                        .disabled(isBusyWithRuntime || orchestrator.stoppingExistingSessionID != nil)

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
                        .disabled(orchestrator.stoppingExistingSessionID != nil)
                    }
                    .padding(10)
                    .background(
                        Color.white.opacity(0.04),
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                }
            }
        }
        .padding(18)
        .elevatedCard(cornerRadius: 16, tint: hasSessions ? LiquidGlassPalette.cyanAccent : nil)
    }

    private func runAutoFixEnvironment() {
        Task {
            await controller.repairAllPreFlightPrerequisites()
            await orchestrator.refreshAuthStatus()
        }
    }
}

#if DEBUG
#Preview("Account & Environment") {
    let controller = AppController(
        orchestrator: ColabOrchestrator(
            settings: .default,
            autoOpenBrowserOnReady: false
        )
    )
    return AccountSetupView(
        controller: controller,
        orchestrator: controller.orchestrator
    )
    .frame(width: 900, height: 680)
    .background(LiquidGlassCanvasBackdrop(accentColor: LiquidGlassPalette.amberAccent))
    .preferredColorScheme(.dark)
}
#endif
