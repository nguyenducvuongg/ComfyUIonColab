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

            VStack(alignment: .leading, spacing: 18) {
                headerView
                instructionAndInputView
                footerActionsView
            }
            .padding(24)
            .elevatedCard(cornerRadius: 22, tint: LiquidGlassPalette.amberAccent)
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
            let urgencyColor = remaining <= 30 ? LiquidGlassPalette.redAccent : LiquidGlassPalette.amberAccent

            VStack(alignment: .leading, spacing: 6) {
                HStack(spacing: 6) {
                    Text(AppStrings.text(.driveAuthCountdownLabel, language: language))
                        .font(.system(size: 12))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                    Text(LiquidGlassFormatters.formatDuration(remaining))
                        .font(.system(size: 12, weight: .bold).monospacedDigit())
                        .foregroundStyle(urgencyColor)
                }

                ProgressView(value: ratio)
                    .tint(urgencyColor)
                    .controlSize(.small)
            }
        }
    }

    @ViewBuilder
    private var instructionAndInputView: some View {
        VStack(alignment: .leading, spacing: 12) {
            if case .colabOAuth = presentation {
                VStack(alignment: .leading, spacing: 6) {
                    oauthStepRow(number: "1", text: AppStrings.text(.authStep1, language: language))
                    oauthStepRow(number: "2", text: AppStrings.text(.authStep2, language: language))
                    oauthStepRow(number: "3", text: AppStrings.text(.authStep3, language: language))
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    Color.white.opacity(0.04),
                    in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                )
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

                    Button {
                        NSWorkspace.shared.open(authURL)
                    } label: {
                        Label(
                            AppStrings.text(.colabAuthOpenBrowser, language: language),
                            systemImage: "arrow.up.right.square"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.cyanAccent)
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
                HStack(spacing: 8) {
                    TextField(codePlaceholder, text: $authCodeInput)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, design: .monospaced))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 9)
                        .background(
                            LiquidGlassPalette.consoleBackground,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(LiquidGlassPalette.hairlineHighContrast, lineWidth: 1)
                        )
                        .focused($isCodeFieldFocused)
                        .disabled(isSubmitting)
                        .onSubmit {
                            submitIfReady()
                        }

                    Button {
                        if let pasted = NSPasteboard.general.string(forType: .string) {
                            authCodeInput = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    } label: {
                        Label(
                            AppStrings.text(.colabAuthPasteButton, language: language),
                            systemImage: "doc.on.clipboard"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.indigoAccent)
                    .disabled(isSubmitting)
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
                Button {
                    if let onCancel {
                        onCancel()
                    } else if orchestrator.isSigningIn {
                        Task { await orchestrator.cancelColabSignIn() }
                    } else {
                        Task { await orchestrator.stopSession() }
                    }
                } label: {
                    Text(AppStrings.text(.cancelButton, language: language))
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button {
                    submitIfReady()
                } label: {
                    HStack(spacing: 6) {
                        if isSubmitting {
                            ProgressView()
                                .controlSize(.mini)
                        }
                        Text(
                            isSubmitting
                                ? AppStrings.text(.authSubmittingButton, language: language)
                                : primarySubmitTitle
                        )
                    }
                }
                .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.emeraldAccent)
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
        HStack(alignment: .top, spacing: 8) {
            Text(number)
                .font(.system(size: 10.5, weight: .bold).monospacedDigit())
                .foregroundStyle(LiquidGlassPalette.amberAccent)
                .frame(width: 18, height: 18)
                .background(LiquidGlassPalette.amberAccent.opacity(0.16), in: Circle())

            Text(text)
                .font(.system(size: 12))
                .foregroundStyle(LiquidGlassPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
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
    .preferredColorScheme(.dark)
}
#endif
