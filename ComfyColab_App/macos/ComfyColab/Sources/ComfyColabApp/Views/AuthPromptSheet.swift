import AppKit
import ComfyColabCore
import SwiftUI

enum AuthPromptPresentation: Identifiable, Equatable {
    case colabOAuth(authURL: URL?)
    case driveMount(authURL: URL?, promptKind: DrivePromptKind, deadline: Date)

    var id: String {
        switch self {
        case .colabOAuth:
            return "colab-oauth"
        case .driveMount(_, let kind, _):
            return "drive-mount-\(kind)"
        }
    }

    init?(from state: AppState) {
        switch state {
        case .waitingForColabAuth(let authURL):
            self = .colabOAuth(authURL: authURL)
        case .waitingForDriveAuth(let authURL, let promptKind, let deadline):
            self = .driveMount(authURL: authURL, promptKind: promptKind, deadline: deadline)
        default:
            return nil
        }
    }
}

struct AuthPromptSheet: View {
    let presentation: AuthPromptPresentation
    @ObservedObject var orchestrator: ColabOrchestrator

    var onCancel: (() -> Void)? = nil

    @State private var authCodeInput: String = ""
    @State private var isSubmitting: Bool = false
    @FocusState private var isCodeFieldFocused: Bool

    private var language: AppLanguage {
        orchestrator.settings.language
    }

    var body: some View {
        ZStack {
            LiquidGlassCanvasBackdrop(accentColor: LiquidGlassPalette.amberAccent)

            FLXCard {
                headerView
                instructionAndInputView
                footerActionsView
            }
            .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.amberAccent, padding: 24, spacing: 18))
            .padding(20)
        }
        .frame(width: 560)
        .fixedSize(horizontal: false, vertical: true)
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(true)
        .onAppear {
            authCodeInput = ""
            isSubmitting = false
            isCodeFieldFocused = true
        }
        .onChange(of: presentation.id) { _, _ in
            authCodeInput = ""
            isSubmitting = false
            isCodeFieldFocused = true
        }
    }

    @ViewBuilder
    private var headerView: some View {
        HStack(spacing: 12) {
            Image(systemName: iconName)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.amberAccent)
                .frame(width: 42, height: 42)
                .liquidGlassPill(tint: LiquidGlassPalette.amberAccent)

            VStack(alignment: .leading, spacing: 3) {
                Text(titleText)
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                if case .driveMount(_, _, let deadline) = presentation {
                    driveCountdownView(deadline: deadline)
                } else {
                    Text(AppStrings.text(.statusWaitingForColabAuth, language: language))
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                }
            }

            Spacer()
        }
    }

    @ViewBuilder
    private func driveCountdownView(deadline: Date) -> some View {
        TimelineView(.periodic(from: .now, by: 0.5)) { context in
            let remaining = max(0, deadline.timeIntervalSince(context.date))
            let ratio = max(0, min(1, remaining / 120.0))

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 8) {
                    Text(AppStrings.text(.driveAuthCountdownLabel, language: language))
                        .font(.system(size: 12))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                    FLXBadge(
                        LiquidGlassFormatters.formatDuration(remaining),
                        variant: remaining <= 30 ? .destructive : .secondary
                    )
                    .monospacedDigit()
                }

                FLXProgressView(
                    value: ratio,
                    variant: remaining <= 30 ? .destructive : .primary
                )
            }
        }
    }

    @ViewBuilder
    private var instructionAndInputView: some View {
        VStack(alignment: .leading, spacing: 12) {
            if case .colabOAuth = presentation {
                FLXItemGroup {
                    oauthStepRow(number: "1", text: AppStrings.text(.authStep1, language: language))
                    oauthStepRow(number: "2", text: AppStrings.text(.authStep2, language: language))
                    oauthStepRow(number: "3", text: AppStrings.text(.authStep3, language: language))
                }
            } else {
                Text(instructionText)
                    .font(.system(size: 13))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            if let authURL {
                HStack(spacing: 10) {
                    Text(authURL.absoluteString)
                        .font(.system(size: 11, design: .monospaced))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    FLXButton(
                        AppStrings.text(.colabAuthOpenBrowser, language: language),
                        systemImage: "arrow.up.right.square",
                        variant: .secondary
                    ) {
                        NSWorkspace.shared.open(authURL)
                    }
                    .controlSize(.small)
                }
                .padding(10)
                .background(LiquidGlassPalette.consoleBackground, in: RoundedRectangle(cornerRadius: 10, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .strokeBorder(LiquidGlassPalette.hairline, lineWidth: 1)
                )
            } else {
                Text(AppStrings.text(.authNoURLHint, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }

            if requiresTextCodeInput {
                FLXTextFieldGroup(codePlaceholder, text: $authCodeInput) {
                    EmptyView()
                } trailing: {
                    FLXTextFieldGroupAddon {
                        FLXButton(
                            AppStrings.text(.colabAuthPasteButton, language: language),
                            systemImage: "doc.on.clipboard",
                            variant: .ghost
                        ) {
                            if let pasted = NSPasteboard.general.string(forType: .string) {
                                authCodeInput = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
                            }
                        }
                        .controlSize(.small)
                        .disabled(isSubmitting)
                    }
                }
                .focused($isCodeFieldFocused)
                .disabled(isSubmitting)
                .onSubmit {
                    submitIfReady()
                }
            }

            if case .driveMount = presentation {
                Text(AppStrings.text(.authTimeoutWarning, language: language))
                    .font(.system(size: 11))
                    .foregroundStyle(LiquidGlassPalette.textTertiary)
            }
        }
    }

    @ViewBuilder
    private var footerActionsView: some View {
        LiquidGlassContainer(spacing: 10) {
            HStack {
                FLXButton(
                    AppStrings.text(.cancelButton, language: language),
                    role: .destructive,
                    variant: .outline
                ) {
                    if let onCancel {
                        onCancel()
                    } else if orchestrator.isSigningIn {
                        Task { await orchestrator.cancelColabSignIn() }
                    } else {
                        Task { await orchestrator.stopSession() }
                    }
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                FLXButton(variant: .primary) {
                    submitIfReady()
                } label: {
                    HStack(spacing: 6) {
                        if isSubmitting {
                            FLXProgressView()
                                .controlSize(.mini)
                                .preferredColorScheme(.light)
                        }
                        Text(
                            isSubmitting
                                ? AppStrings.text(.authSubmittingButton, language: language)
                                : primarySubmitTitle
                        )
                    }
                }
                .disabled(isSubmitDisabled || isSubmitting)
                .keyboardShortcut(.defaultAction)
            }
        }
    }

    private var iconName: String {
        switch presentation {
        case .colabOAuth:
            return "person.badge.key.fill"
        case .driveMount:
            return "externaldrive.badge.checkmark"
        }
    }

    private var titleText: String {
        switch presentation {
        case .colabOAuth:
            return AppStrings.text(.colabAuthTitle, language: language)
        case .driveMount:
            return AppStrings.text(.driveAuthTitle, language: language)
        }
    }

    private var instructionText: String {
        switch presentation {
        case .colabOAuth:
            return AppStrings.text(.colabAuthInstruction, language: language)
        case .driveMount(_, let kind, _):
            switch kind {
            case .pressEnter:
                return AppStrings.text(.driveAuthPressEnterInstruction, language: language)
            case .pasteCode:
                return AppStrings.text(.driveAuthPasteCodeInstruction, language: language)
            }
        }
    }

    private var authURL: URL? {
        switch presentation {
        case .colabOAuth(let url), .driveMount(let url, _, _):
            return url
        }
    }

    private var requiresTextCodeInput: Bool {
        switch presentation {
        case .colabOAuth:
            return true
        case .driveMount(_, let kind, _):
            return kind == .pasteCode
        }
    }

    private var codePlaceholder: String {
        switch presentation {
        case .colabOAuth:
            return AppStrings.text(.colabAuthCodePlaceholder, language: language)
        case .driveMount:
            return AppStrings.text(.driveAuthCodePlaceholder, language: language)
        }
    }

    private var primarySubmitTitle: String {
        switch presentation {
        case .colabOAuth:
            return AppStrings.text(.colabAuthSubmit, language: language)
        case .driveMount:
            return AppStrings.text(.driveAuthConfirmButton, language: language)
        }
    }

    private var trimmedInput: String {
        authCodeInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSubmitDisabled: Bool {
        requiresTextCodeInput && trimmedInput.isEmpty
    }

    private func oauthStepRow(number: String, text: String) -> some View {
        FLXItem(variant: .muted, size: .extraSmall) {
            FLXItemMedia {
                Text(number)
                    .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                    .foregroundStyle(LiquidGlassPalette.amberAccent)
                    .frame(width: 20, height: 20)
                    .background(LiquidGlassPalette.amberAccent.opacity(0.16), in: Circle())
            }
            FLXItemContent {
                Text(text)
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private func submitIfReady() {
        guard !isSubmitDisabled, !isSubmitting else { return }
        isSubmitting = true
        if requiresTextCodeInput {
            orchestrator.submitAuthInput(trimmedInput)
        } else {
            orchestrator.submitAuthInput("")
        }
    }
}

#if DEBUG
#Preview("Colab OAuth Sheet") {
    AuthPromptSheet(
        presentation: .colabOAuth(
            authURL: URL(string: "https://accounts.google.com/o/oauth2/auth?client_id=764&token_usage=remote")
        ),
        orchestrator: ColabOrchestrator(
            settings: .default,
            autoOpenBrowserOnReady: false
        ),
        onCancel: {}
    )
    .flxTheme(.comfyColab)
    .preferredColorScheme(.dark)
}
#endif
