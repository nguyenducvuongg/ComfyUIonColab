import ComfyColabCore
import SwiftUI

struct AccountSetupView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator

    @State private var isCheckingSessions = false
    @State private var isConfirmingStopAll = false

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
        .stopAllSessionsAlert(
            isPresented: $isConfirmingStopAll,
            orchestrator: orchestrator,
            language: language
        )
    }

    // MARK: - 1. Google Colab Account Card

    private var googleAccountCard: some View {
        let tint = authTintColor
        return FLXCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .top, spacing: 12) {
                    if case .signedIn(let email, _, _, _) = orchestrator.authStatus {
                        FLXAvatar(size: .medium) {
                            FLXAvatarFallback(email.emailInitials)
                        }
                    }

                    VStack(alignment: .leading, spacing: 3) {
                        Label(
                            AppStrings.text(.accountSectionTitle, language: language),
                            systemImage: "person.crop.circle.badge.checkmark"
                        )
                        .flxFont(.headline, weight: .semibold)
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                        Text(AppStrings.text(.accountSectionSubtitle, language: language))
                            .flxFont(.subheadline)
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
                        FLXButton(
                            AppStrings.text(.accountCancelSignInButton, language: language),
                            systemImage: "xmark.circle",
                            role: .destructive,
                            variant: .outline
                        ) {
                            Task { await orchestrator.cancelColabSignIn() }
                        }
                    } else if orchestrator.authStatus.isSignedIn {
                        FLXButton(
                            AppStrings.text(.accountRefreshButton, language: language),
                            systemImage: "arrow.clockwise",
                            variant: .secondary
                        ) {
                            Task { await orchestrator.refreshAuthStatus() }
                        }

                        FLXButton(
                            AppStrings.text(.accountAddAnotherButton, language: language),
                            systemImage: "person.badge.plus",
                            variant: .outline
                        ) {
                            Task { await orchestrator.addAnotherAccount() }
                        }
                        .disabled(isBusyWithRuntime || orchestrator.isSwitchingAccount || report.colabBinaryURL == nil)

                        Spacer()

                        FLXButton(
                            AppStrings.text(.accountSignOutButton, language: language),
                            systemImage: "rectangle.portrait.and.arrow.right",
                            role: .destructive,
                            variant: .outline
                        ) {
                            Task { await orchestrator.signOutOfColab() }
                        }
                        .disabled(isBusyWithRuntime || orchestrator.isSwitchingAccount)
                    } else {
                        FLXButton(
                            AppStrings.text(.accountSignInButton, language: language),
                            systemImage: "person.badge.key.fill",
                            variant: .primary
                        ) {
                            Task { await orchestrator.signInToColab() }
                        }
                        .disabled(report.colabBinaryURL == nil || isBusyWithRuntime)

                        FLXButton(
                            AppStrings.text(.accountRefreshButton, language: language),
                            systemImage: "arrow.clockwise",
                            variant: .secondary
                        ) {
                            Task { await orchestrator.refreshAuthStatus() }
                        }
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: tint, padding: 18))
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

    @ViewBuilder
    private var authStatusBadge: some View {
        switch orchestrator.authStatus {
        case .signedIn:
            FLXBadge(AppStrings.text(.accountSignedInBadge, language: language), variant: .primary)
        case .checking:
            HStack(spacing: 6) {
                FLXProgressView()
                    .controlSize(.mini)
                FLXBadge(AppStrings.text(.accountCheckingBadge, language: language), variant: .secondary)
            }
        case .signedOut, .unknown:
            FLXBadge(AppStrings.text(.accountSignedOutBadge, language: language), variant: .secondary)
        case .error:
            FLXBadge(AppStrings.text(.statusError, language: language), variant: .destructive)
        }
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
            VStack(alignment: .leading, spacing: 8) {
                FLXSkeleton()
                    .frame(width: 240, height: 14)
                FLXSkeleton()
                    .frame(width: 170, height: 14)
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
        return FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(alignment: .top, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Label(
                            AppStrings.text(.accountSavedListTitle, language: language),
                            systemImage: "person.2.circle.fill"
                        )
                        .flxFont(.headline, weight: .semibold)
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                        Text(AppStrings.text(.accountSavedListSubtitle, language: language))
                            .flxFont(.footnote)
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                    }

                    Spacer()

                    FLXButton(
                        AppStrings.text(.accountAddAnotherButton, language: language),
                        systemImage: "person.badge.plus",
                        variant: .outline
                    ) {
                        Task { await orchestrator.addAnotherAccount() }
                    }
                    .controlSize(.small)
                    .disabled(!canModifyAccounts || report.colabBinaryURL == nil)
                }

                if orchestrator.isSwitchingAccount {
                    HStack(spacing: 8) {
                        FLXProgressView()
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
                    FLXEmpty {
                        FLXEmptyHeader {
                            FLXEmptyMedia(variant: .icon) {
                                Image(systemName: "person.2")
                            }
                            FLXEmptyDescription(AppStrings.text(.accountSavedEmptyHint, language: language))
                        }
                    }
                } else {
                    FLXItemGroup {
                        ForEach(orchestrator.savedAccounts) { account in
                            let isActive = orchestrator.authStatus.email?
                                .caseInsensitiveCompare(account.email) == .orderedSame
                            FLXItem(variant: .muted, size: .small) {
                                FLXItemMedia {
                                    FLXAvatar(size: .small) {
                                        FLXAvatarFallback(account.email.emailInitials)
                                    }
                                }

                                FLXItemContent {
                                    HStack(spacing: 8) {
                                        FLXItemTitle(account.email)
                                        if isActive {
                                            FLXBadge(AppStrings.text(.accountActiveBadge, language: language), variant: .primary)
                                        }
                                    }

                                    let subtitleParts: [String] = {
                                        var parts: [String] = []
                                        if let balance = account.lastBalance {
                                            parts.append(LiquidGlassFormatters.formatComputeUnits(balance))
                                        }
                                        if let rate = account.lastUsageRatePerHour {
                                            parts.append(LiquidGlassFormatters.formatBurnRate(rate))
                                        }
                                        parts.append(account.provider)
                                        return parts
                                    }()
                                    FLXItemDescription(subtitleParts.joined(separator: " · "))
                                }

                                FLXItemActions {
                                    if !isActive {
                                        FLXButton(
                                            AppStrings.text(.accountSwitchButton, language: language),
                                            systemImage: "arrow.triangle.2.circlepath",
                                            variant: .secondary
                                        ) {
                                            Task { await orchestrator.switchToAccount(account) }
                                        }
                                        .controlSize(.small)
                                        .disabled(!canModifyAccounts)
                                    }

                                    FLXButton(
                                        AppStrings.text(.accountRemoveButton, language: language),
                                        systemImage: "trash",
                                        role: .destructive,
                                        variant: .outline
                                    ) {
                                        Task { await orchestrator.removeSavedAccount(account) }
                                    }
                                    .controlSize(.small)
                                    .disabled(
                                        orchestrator.isSwitchingAccount ||
                                            (isActive && (isBusyWithRuntime || orchestrator.isSigningIn))
                                    )
                                }
                            }
                        }
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.indigoAccent, padding: 18))
    }

    // MARK: - 2. Pre-Flight Environment Checks

    private var preFlightCard: some View {
        let cardTint = report.isReady ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.amberAccent
        return FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Label(
                        AppStrings.text(.preFlightTitle, language: language),
                        systemImage: report.isReady ? "checkmark.shield.fill" : "wrench.and.screwdriver.fill"
                    )
                    .flxFont(.headline, weight: .semibold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer()

                    if !report.isReady {
                        FLXButton(variant: .primary) {
                            runAutoFixEnvironment()
                        } label: {
                            HStack(spacing: 6) {
                                if controller.isRepairingPreFlight {
                                    FLXProgressView()
                                        .controlSize(.mini)
                                        .preferredColorScheme(.light)
                                }
                                Text(
                                    AppStrings.text(
                                        controller.isRepairingPreFlight ? .preFlightInstalling : .preFlightMissingAction,
                                        language: language
                                    )
                                )
                            }
                        }
                        .controlSize(.small)
                        .disabled(controller.isRepairingPreFlight)
                    } else {
                        FLXBadge(AppStrings.text(.preFlightReady, language: language), variant: .secondary)
                    }

                    FLXButton(variant: .outline) {
                        orchestrator.refreshPreFlight()
                        Task { await orchestrator.refreshAuthStatus() }
                    } label: {
                        Image(systemName: "arrow.clockwise")
                    }
                    .controlSize(.small)
                    .accessibilityLabel(AppStrings.text(.preFlightRefreshAction, language: language))
                    .help(AppStrings.text(.preFlightRefreshAction, language: language))
                }

                Divider()
                    .overlay(LiquidGlassPalette.borderSubtle)

                FLXItemGroup {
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

                    FLXItemSeparator()

                    preFlightRow(
                        isOK: report.hasSSHKey,
                        title: AppStrings.text(.preFlightSSHKey, language: language),
                        detail: "~/.ssh/id_ed25519",
                        actionTitle: AppStrings.text(.preFlightGenerateSSHKey, language: language),
                        actionDisabled: controller.isRepairingPreFlight
                    ) {
                        controller.generateSSHKeyOnly()
                    }

                    FLXItemSeparator()

                    preFlightRow(
                        isOK: report.updateCheckDisabled,
                        title: AppStrings.text(.preFlightCLISettings, language: language),
                        detail: "~/.config/colab-cli/settings.json",
                        actionTitle: AppStrings.text(.preFlightApplyCLISettings, language: language),
                        actionDisabled: controller.isRepairingPreFlight
                    ) {
                        controller.applyCLISettingsOnly()
                    }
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
        }
        .flxCardStyle(FLXComfyCardStyle(tint: cardTint, padding: 18))
    }

    private func preFlightRow(
        isOK: Bool,
        title: String,
        detail: String?,
        actionTitle: String,
        actionDisabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        FLXItem(size: .extraSmall) {
            FLXItemMedia {
                Image(systemName: isOK ? "checkmark.circle.fill" : "exclamationmark.triangle.fill")
                    .font(.system(size: 14))
                    .foregroundStyle(isOK ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.amberAccent)
            }

            FLXItemContent {
                FLXItemTitle(title)
                if let detail {
                    FLXItemDescription(detail)
                }
            }

            if !isOK {
                FLXItemActions {
                    FLXButton(actionTitle, variant: .outline, action: action)
                        .controlSize(.small)
                        .disabled(actionDisabled)
                }
            }
        }
    }

    // MARK: - 3. Active Remote Sessions

    private var activeSessionsCard: some View {
        let hasSessions = !orchestrator.existingSessions.isEmpty
        let hasAssignments = (orchestrator.computeUsage?.activeAssignments ?? 0) > 0
        let showKillAll = hasSessions || orchestrator.canForceStopRemoteRuntime || hasAssignments
        let anyKillInFlight = orchestrator.stoppingExistingSessionID != nil || orchestrator.isStoppingAllSessions

        return FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                HStack(spacing: 8) {
                    Label(
                        AppStrings.text(.accountSessionsCardTitle, language: language),
                        systemImage: "server.rack"
                    )
                    .flxFont(.headline, weight: .semibold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer()

                    FLXButton(variant: .secondary) {
                        Task {
                            isCheckingSessions = true
                            await orchestrator.verifyNoActiveSessions()
                            isCheckingSessions = false
                        }
                    } label: {
                        HStack(spacing: 5) {
                            if isCheckingSessions {
                                FLXProgressView().controlSize(.mini)
                            } else {
                                Image(systemName: "arrow.clockwise")
                            }
                            Text(AppStrings.text(.verifySessionsStoppedButton, language: language))
                        }
                    }
                    .controlSize(.small)
                    .disabled(isCheckingSessions || anyKillInFlight)

                    if showKillAll {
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
                }

                Divider()
                    .overlay(LiquidGlassPalette.borderSubtle)

                if let verification = orchestrator.lastStopVerification {
                    StopVerificationBannerCard(
                        result: verification,
                        language: language,
                        isBusy: isBusyWithRuntime || anyKillInFlight || isCheckingSessions,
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

                if !hasSessions {
                    if hasAssignments {
                        UnlistedAssignmentsCallout(language: language)
                    } else {
                        FLXEmpty {
                            FLXEmptyHeader {
                                FLXEmptyMedia(variant: .icon) {
                                    Image(systemName: "server.rack")
                                }
                                FLXEmptyDescription(AppStrings.text(.accountSessionsEmptyHint, language: language))
                            }
                        }
                    }
                } else {
                    FLXItemGroup {
                        ForEach(orchestrator.existingSessions) { record in
                            RemoteSessionItemRow(
                                record: record,
                                language: language,
                                disableActions: isBusyWithRuntime || anyKillInFlight || isCheckingSessions,
                                disableStopOnly: anyKillInFlight || isCheckingSessions,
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
        .flxCardStyle(FLXComfyCardStyle(tint: hasSessions ? LiquidGlassPalette.cyanAccent : nil, padding: 18))
    }

    private func runAutoFixEnvironment() {
        Task {
            await controller.repairAllPreFlightPrerequisites()
            await orchestrator.refreshAuthStatus()
        }
    }
}

/// Callout rendered when `colab usage` reports active GPU assignments absent from `colab sessions`.
struct UnlistedAssignmentsCallout: View {
    let language: AppLanguage

    var body: some View {
        HStack(alignment: .top, spacing: 8) {
            Image(systemName: "exclamationmark.triangle.fill")
                .foregroundStyle(LiquidGlassPalette.amberAccent)
            Text(AppStrings.text(.unlistedAssignmentsWarning, language: language))
                .flxFont(.footnote)
                .foregroundStyle(LiquidGlassPalette.amberAccent)
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(LiquidGlassPalette.amberAccent.opacity(0.08), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
    }
}

/// Shared row displaying a discovered session or orphaned `[?]` server assignment with Re-attach/Delete controls.
struct RemoteSessionItemRow: View {
    let record: ColabSessionRecord
    let language: AppLanguage
    let disableActions: Bool
    var disableStopOnly: Bool? = nil
    let isStoppingThis: Bool
    let onReattach: () -> Void
    let onStop: () -> Void

    var body: some View {
        FLXItem(variant: .muted, size: .small) {
            FLXItemContent {
                HStack(spacing: 8) {
                    FLXItemTitle(record.id)
                    FLXBadge(record.gpu ?? "CPU", variant: .secondary)
                    if record.isOrphaned {
                        FLXBadge(AppStrings.text(.orphanedSessionBadge, language: language), variant: .destructive)
                    }
                }
                FLXItemDescription(
                    record.isOrphaned
                        ? "\(AppStrings.text(.orphanedSessionTitle, language: language)) · \(record.status)"
                        : record.status
                )
            }

            FLXItemActions {
                if record.canReattach {
                    FLXButton(AppStrings.text(.reattachButton, language: language), variant: .primary, action: onReattach)
                        .controlSize(.small)
                        .disabled(disableActions)
                }

                FLXButton(role: .destructive, variant: .outline, action: onStop) {
                    if isStoppingThis {
                        FLXProgressView().controlSize(.mini)
                    } else {
                        Text(AppStrings.text(.stopExistingSessionButton, language: language))
                    }
                }
                .controlSize(.small)
                .disabled(disableStopOnly ?? disableActions)
            }
        }
    }
}

/// Shared banner surfacing post-stop session audit status (`verifiedClear`, `remainingActive`, or `unverified`).
struct StopVerificationBannerCard: View {
    let result: StopVerificationResult
    let language: AppLanguage
    let isBusy: Bool
    let onVerify: () -> Void
    let onStopAll: () -> Void
    let onDismiss: () -> Void

    private static let timeFormatter: DateFormatter = {
        let formatter = DateFormatter()
        formatter.dateFormat = "HH:mm:ss"
        return formatter
    }()

    var body: some View {
        let presentation = resolvedPresentation
        return FLXCard {
            HStack(alignment: .top, spacing: 12) {
                Image(systemName: presentation.symbol)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(presentation.tint)
                    .padding(.top, 2)

                VStack(alignment: .leading, spacing: 4) {
                    HStack(spacing: 8) {
                        Text(presentation.title)
                            .flxFont(.subheadline, weight: .semibold)
                            .foregroundStyle(LiquidGlassPalette.textPrimary)

                        Text(Self.timeFormatter.string(from: presentation.verifiedAt))
                            .font(.system(size: 11).monospacedDigit())
                            .foregroundStyle(LiquidGlassPalette.textTertiary)
                    }

                    Text(presentation.detail)
                        .flxFont(.footnote)
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 8)

                HStack(spacing: 6) {
                    if presentation.showStopAll {
                        FLXButton(
                            AppStrings.text(.stopAllSessionsButton, language: language),
                            systemImage: "trash.circle.fill",
                            role: .destructive,
                            variant: .outline,
                            action: onStopAll
                        )
                        .controlSize(.small)
                        .disabled(isBusy)
                    }

                    FLXButton(variant: .outline, action: onVerify) {
                        Image(systemName: "arrow.clockwise")
                    }
                    .controlSize(.small)
                    .disabled(isBusy)
                    .accessibilityLabel(AppStrings.text(.verifySessionsStoppedButton, language: language))

                    FLXButton(variant: .ghost, action: onDismiss) {
                        Image(systemName: "xmark")
                    }
                    .controlSize(.small)
                    .accessibilityLabel(AppStrings.text(.downloaderCloseButton, language: language))
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: presentation.tint, padding: 14))
    }

    private var resolvedPresentation: (title: String, detail: String, symbol: String, tint: Color, verifiedAt: Date, showStopAll: Bool) {
        switch result {
        case .verifiedClear(let terminatedCount, let remainingBalance, let verifiedAt):
            var parts = [AppStrings.text(.stopVerificationClearDetail, language: language)]
            if terminatedCount > 0 {
                parts.append(language == .vi ? "Đã ngắt: \(terminatedCount) phiên." : "Terminated: \(terminatedCount) session(s).")
            }
            if let balance = remainingBalance {
                parts.append(String(format: "%.2f CU", balance))
            }
            return (
                AppStrings.text(.stopVerificationClearTitle, language: language),
                parts.joined(separator: " · "),
                "checkmark.shield.fill",
                LiquidGlassPalette.emeraldAccent,
                verifiedAt,
                false
            )

        case .remainingActive(let sessionsCount, let assignmentsCount, let burnRatePerHour, let verifiedAt):
            let title = "\(AppStrings.text(.stopVerificationRemainingTitle, language: language)) (\(assignmentsCount))"
            var parts = [AppStrings.text(.stopVerificationRemainingHint, language: language)]
            parts.append(
                language == .vi
                    ? "Phiên CLI: \(sessionsCount) · Phân bổ: \(assignmentsCount)"
                    : "CLI sessions: \(sessionsCount) · Assignments: \(assignmentsCount)"
            )
            if let burn = burnRatePerHour, burn > 0 {
                parts.append(String(format: "~%.2f CU/hr", burn))
            }
            return (
                title,
                parts.joined(separator: " · "),
                "exclamationmark.triangle.fill",
                LiquidGlassPalette.redAccent,
                verifiedAt,
                true
            )

        case .unverified(let detail, let verifiedAt):
            return (
                AppStrings.text(.stopVerificationUnverifiedTitle, language: language),
                detail,
                "questionmark.circle.fill",
                LiquidGlassPalette.amberAccent,
                verifiedAt,
                false
            )
        }
    }
}

private struct StopAllSessionsAlertModifier: ViewModifier {
    @Binding var isPresented: Bool
    @ObservedObject var orchestrator: ColabOrchestrator
    let language: AppLanguage

    func body(content: Content) -> some View {
        content.alert(
            AppStrings.text(.stopAllSessionsConfirmTitle, language: language),
            isPresented: $isPresented
        ) {
            Button(role: .destructive) {
                Task { await orchestrator.stopAllSessions() }
            } label: {
                Text(AppStrings.text(.stopAllSessionsConfirmAction, language: language))
            }
            Button(role: .cancel) {} label: {
                Text(AppStrings.text(.cancelButton, language: language))
            }
        } message: {
            Text(AppStrings.text(.stopAllSessionsConfirmBody, language: language))
        }
    }
}

extension View {
    func stopAllSessionsAlert(
        isPresented: Binding<Bool>,
        orchestrator: ColabOrchestrator,
        language: AppLanguage
    ) -> some View {
        modifier(StopAllSessionsAlertModifier(isPresented: isPresented, orchestrator: orchestrator, language: language))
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
    .flxTheme(.comfyColab)
    .preferredColorScheme(.dark)
}
#endif
