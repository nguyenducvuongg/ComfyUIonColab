import AppKit
import ComfyColabCore
import SwiftUI

struct ModelDownloaderSheet: View {
    @ObservedObject var orchestrator: ColabOrchestrator
    @Environment(\.dismiss) private var dismiss

    @State private var mode: DownloadMode = .single
    @State private var urlInput: String = ""
    @State private var selectedFolderOption: String = "checkpoints"
    @State private var customFolderInput: String = ""
    @State private var customFilenameInput: String = ""
    @State private var batchTextInput: String = ""
    @State private var civitaiKeyInput: String = ""
    @State private var hfTokenInput: String = ""
    @State private var skipExisting: Bool = true
    @State private var errorMessage: String?
    @State private var didCompleteSuccessfully: Bool = false

    private static let customFolderTag = "__custom__"

    private var language: AppLanguage {
        orchestrator.settings.language
    }

    private var isSessionReady: Bool {
        if case .ready = orchestrator.state {
            return true
        }
        return false
    }

    private var resolvedFolder: String {
        if selectedFolderOption == Self.customFolderTag {
            return customFolderInput.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return selectedFolderOption
    }

    private var trimmedURL: String {
        urlInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var trimmedFilename: String {
        customFilenameInput.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isSingleURLValid: Bool {
        ModelDownloadRequest.isValidHTTPURL(trimmedURL)
    }

    private var isFolderValid: Bool {
        !resolvedFolder.isEmpty && !resolvedFolder.contains("\n") && !resolvedFolder.contains("\r")
    }

    private var isFilenameValid: Bool {
        trimmedFilename.isEmpty || ModelDownloadRequest.isValidSingleSegmentFilename(trimmedFilename)
    }

    private var batchEntryCount: Int {
        ModelDownloadRequest.validBatchEntryCount(in: batchTextInput)
    }

    private var currentRequest: ModelDownloadRequest {
        ModelDownloadRequest(
            mode: mode,
            url: trimmedURL,
            folder: resolvedFolder,
            customFilename: trimmedFilename.isEmpty ? nil : trimmedFilename,
            batchText: batchTextInput,
            civitaiApiKey: civitaiKeyInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : civitaiKeyInput,
            hfToken: hfTokenInput.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? nil : hfTokenInput,
            skipExisting: skipExisting
        )
    }

    private var isFormValid: Bool {
        switch mode {
        case .single:
            return isSingleURLValid && isFolderValid && isFilenameValid
        case .batch:
            return batchEntryCount > 0
        }
    }

    private var accentColor: Color {
        if errorMessage != nil {
            return LiquidGlassPalette.redAccent
        }
        if didCompleteSuccessfully && !orchestrator.isDownloadingModel {
            return LiquidGlassPalette.emeraldAccent
        }
        return LiquidGlassPalette.indigoAccent
    }

    var body: some View {
        ZStack {
            LiquidGlassCanvasBackdrop(accentColor: accentColor)

            VStack(spacing: 0) {
                headerView
                    .padding(.horizontal, 24)
                    .padding(.top, 20)
                    .padding(.bottom, 14)

                Divider()
                    .overlay(LiquidGlassPalette.hairline)

                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        if !isSessionReady {
                            HStack(spacing: 10) {
                                Image(systemName: "exclamationmark.triangle.fill")
                                    .font(.system(size: 13))
                                    .foregroundStyle(LiquidGlassPalette.amberAccent)
                                Text(AppStrings.text(.downloaderSessionNotReadyNote, language: language))
                                    .flxFont(.subheadline)
                                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                LiquidGlassPalette.amberAccent.opacity(0.10),
                                in: RoundedRectangle(cornerRadius: 12, style: .continuous)
                            )
                            .overlay(
                                RoundedRectangle(cornerRadius: 12, style: .continuous)
                                    .strokeBorder(LiquidGlassPalette.amberAccent.opacity(0.32), lineWidth: 1)
                            )
                        }

                        modeCard

                        if mode == .single {
                            singleModeCard
                        } else {
                            batchModeCard
                        }

                        credentialsAndOptionsCard

                        if orchestrator.isDownloadingModel ||
                            didCompleteSuccessfully ||
                            errorMessage != nil ||
                            orchestrator.modelDownloadStatus != nil ||
                            !orchestrator.modelDownloadLogs.isEmpty {
                            statusAndLogsCard
                        }
                    }
                    .padding(20)
                }

                Divider()
                    .overlay(LiquidGlassPalette.hairline)

                footerActionsView
                    .padding(.horizontal, 24)
                    .padding(.vertical, 14)
            }
        }
        .frame(width: 640, height: 680)
        .preferredColorScheme(.dark)
        .interactiveDismissDisabled(orchestrator.isDownloadingModel)
    }

    // MARK: - Header

    private var headerView: some View {
        HStack(spacing: 12) {
            Image(systemName: "arrow.down.circle.fill")
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.indigoAccent)
                .frame(width: 42, height: 42)
                .liquidGlassPill(tint: LiquidGlassPalette.indigoAccent)

            VStack(alignment: .leading, spacing: 3) {
                Text(AppStrings.text(.downloaderTitle, language: language))
                    .flxFont(.title3, weight: .bold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                Text(AppStrings.text(.downloaderSubtitle, language: language))
                    .flxFont(.footnote)
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }

            Spacer()
        }
    }

    // MARK: - Mode Selector

    private var modeCard: some View {
        FLXCard {
            FLXFieldLabel(AppStrings.text(.downloaderModeLabel, language: language)) {
                Picker(AppStrings.text(.downloaderModeLabel, language: language), selection: $mode) {
                    Text(AppStrings.text(.downloaderModeSingle, language: language))
                        .tag(DownloadMode.single)
                    Text(AppStrings.text(.downloaderModeBatch, language: language))
                        .tag(DownloadMode.batch)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .disabled(orchestrator.isDownloadingModel)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }

    // MARK: - Single URL Mode

    private var singleModeCard: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: FLXSpacing.lg) {
                FLXFormField {
                    FLXFieldLabel(AppStrings.text(.downloaderUrlLabel, language: language)) {
                        FLXTextFieldGroup(
                            AppStrings.text(.downloaderUrlPlaceholder, language: language),
                            text: $urlInput
                        ) {
                            EmptyView()
                        } trailing: {
                            FLXTextFieldGroupAddon {
                                Button {
                                    if let pasted = NSPasteboard.general.string(forType: .string) {
                                        urlInput = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
                                    }
                                } label: {
                                    Image(systemName: "doc.on.clipboard")
                                        .font(.system(size: 12, weight: .semibold))
                                        .foregroundStyle(LiquidGlassPalette.cyanAccent)
                                }
                                .buttonStyle(.plain)
                                .disabled(orchestrator.isDownloadingModel)
                                .help(AppStrings.text(.colabAuthPasteButton, language: language))
                                .accessibilityLabel(AppStrings.text(.colabAuthPasteButton, language: language))
                            }
                        }
                        .disabled(orchestrator.isDownloadingModel)
                    }

                    if !trimmedURL.isEmpty && !isSingleURLValid {
                        FLXFormFieldError(AppStrings.text(.downloaderValidationInvalidUrl, language: language))
                    }
                }

                FLXFieldLabel(AppStrings.text(.downloaderFolderLabel, language: language)) {
                    Picker(AppStrings.text(.downloaderFolderLabel, language: language), selection: $selectedFolderOption) {
                        ForEach(ModelDownloadRequest.canonicalFolders, id: \.self) { folder in
                            Text("models/\(folder)").tag(folder)
                        }
                        Divider()
                        Text(AppStrings.text(.downloaderCustomFolderOption, language: language))
                            .tag(Self.customFolderTag)
                    }
                    .labelsHidden()
                    .pickerStyle(.menu)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 8)
                    .padding(.vertical, 6)
                    .background(
                        LiquidGlassPalette.consoleBackground,
                        in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 9, style: .continuous)
                            .strokeBorder(LiquidGlassPalette.hairline, lineWidth: 1)
                    )
                    .disabled(orchestrator.isDownloadingModel)
                }

                if selectedFolderOption == Self.customFolderTag {
                    FLXFormField {
                        FLXFieldLabel(AppStrings.text(.downloaderCustomFolderLabel, language: language)) {
                            FLXTextField(
                                AppStrings.text(.downloaderCustomFolderPlaceholder, language: language),
                                text: $customFolderInput
                            )
                            .disabled(orchestrator.isDownloadingModel)
                        }
                        if !isFolderValid {
                            FLXFormFieldError(AppStrings.text(.downloaderValidationInvalidFolder, language: language))
                        }
                    }
                }

                FLXFormField {
                    FLXFieldLabel(AppStrings.text(.downloaderCustomFilenameLabel, language: language)) {
                        FLXTextField(
                            AppStrings.text(.downloaderCustomFilenamePlaceholder, language: language),
                            text: $customFilenameInput
                        )
                        .disabled(orchestrator.isDownloadingModel)
                    }
                    if !isFilenameValid {
                        FLXFormFieldError(AppStrings.text(.downloaderValidationInvalidFilename, language: language))
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }

    // MARK: - Batch Multi-Line Mode

    private var batchModeCard: some View {
        let trimmedBatch = batchTextInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let showBatchError = !trimmedBatch.isEmpty && batchEntryCount == 0

        return FLXCard {
            VStack(alignment: .leading, spacing: FLXSpacing.md) {
                HStack {
                    Text(AppStrings.text(.downloaderModeBatch, language: language))
                        .flxFont(.headline, weight: .semibold)
                        .foregroundStyle(LiquidGlassPalette.textPrimary)

                    Spacer()

                    if batchEntryCount > 0 {
                        FLXBadge("\(batchEntryCount) URL", variant: .secondary)
                            .monospacedDigit()
                    }
                }

                FLXFormField {
                    FLXFormFieldDescription(AppStrings.text(.downloaderBatchHelp, language: language))

                    FLXTextEditor(
                        AppStrings.text(.downloaderBatchPlaceholder, language: language),
                        text: $batchTextInput,
                        size: .large
                    )
                    .disabled(orchestrator.isDownloadingModel)

                    if showBatchError {
                        FLXFormFieldError(AppStrings.text(.downloaderValidationEmptyBatch, language: language))
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }

    // MARK: - Credentials & Options

    private var credentialsAndOptionsCard: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: FLXSpacing.md) {
                FLXCollapsible(AppStrings.text(.downloaderCredentialsTitle, language: language)) {
                    VStack(alignment: .leading, spacing: FLXSpacing.md) {
                        HStack(alignment: .top, spacing: 12) {
                            FLXFormField {
                                FLXFieldLabel(AppStrings.text(.downloaderCivitaiKeyLabel, language: language)) {
                                    FLXSecureField(
                                        AppStrings.text(.downloaderCivitaiKeyPlaceholder, language: language),
                                        text: $civitaiKeyInput
                                    )
                                    .disabled(orchestrator.isDownloadingModel)
                                }
                            }

                            FLXFormField {
                                FLXFieldLabel(AppStrings.text(.downloaderHfTokenLabel, language: language)) {
                                    FLXSecureField(
                                        AppStrings.text(.downloaderHfTokenPlaceholder, language: language),
                                        text: $hfTokenInput
                                    )
                                    .disabled(orchestrator.isDownloadingModel)
                                }
                            }
                        }

                        HStack(spacing: 8) {
                            Image(systemName: "lock.shield.fill")
                                .font(.system(size: 11.5))
                                .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                            Text(AppStrings.text(.downloaderTokenRedactedNote, language: language))
                                .flxFont(.footnote)
                                .foregroundStyle(LiquidGlassPalette.textSecondary)
                        }
                    }
                    .padding(.top, FLXSpacing.xs)
                }

                Divider()
                    .overlay(LiquidGlassPalette.borderSubtle)

                FLXToggle(AppStrings.text(.downloaderSkipExisting, language: language), isOn: $skipExisting)
                    .disabled(orchestrator.isDownloadingModel)
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }

    // MARK: - Live Redacted Status & Progress Logs

    private var statusAndLogsCard: some View {
        let persistedTint: Color? = {
            guard let status = orchestrator.modelDownloadStatus?.lowercased() else { return nil }
            if status.contains("failed") || status.contains("thất bại") || status.contains("hủy") || status.contains("cancel") {
                return LiquidGlassPalette.redAccent
            }
            if status.contains("completed") || status.contains("hoàn tất") {
                return LiquidGlassPalette.emeraldAccent
            }
            return LiquidGlassPalette.cyanAccent
        }()
        let cardTint: Color = {
            if errorMessage != nil { return LiquidGlassPalette.redAccent }
            if didCompleteSuccessfully && !orchestrator.isDownloadingModel {
                return LiquidGlassPalette.emeraldAccent
            }
            if orchestrator.isDownloadingModel {
                return LiquidGlassPalette.cyanAccent
            }
            return persistedTint ?? LiquidGlassPalette.cyanAccent
        }()

        return FLXCard {
            VStack(alignment: .leading, spacing: 10) {
                if orchestrator.isDownloadingModel {
                    HStack(spacing: 10) {
                        FLXProgressView()
                            .controlSize(.small)
                        Text(orchestrator.modelDownloadStatus ?? AppStrings.text(.downloaderDownloadingStatus, language: language))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(LiquidGlassPalette.cyanAccent)
                            .lineLimit(2)
                    }
                } else if let errorMessage {
                    HStack(alignment: .top, spacing: 8) {
                        Image(systemName: "exclamationmark.triangle.fill")
                            .foregroundStyle(LiquidGlassPalette.redAccent)
                        Text(errorMessage)
                            .font(.system(size: 12.5, weight: .medium))
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                } else if didCompleteSuccessfully {
                    HStack(spacing: 8) {
                        Image(systemName: "checkmark.circle.fill")
                            .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                        Text(AppStrings.text(.downloaderSuccessStatus, language: language))
                            .font(.system(size: 12.5, weight: .semibold))
                            .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                    }
                } else if let persistedStatus = orchestrator.modelDownloadStatus {
                    Text(persistedStatus)
                        .font(.system(size: 12.5, weight: .medium))
                        .foregroundStyle(cardTint)
                        .fixedSize(horizontal: false, vertical: true)
                }

                if !orchestrator.modelDownloadLogs.isEmpty {
                    ScrollViewReader { proxy in
                        ScrollView {
                            LazyVStack(alignment: .leading, spacing: 3) {
                                ForEach(Array(orchestrator.modelDownloadLogs.enumerated()), id: \.offset) { idx, line in
                                    Text(line)
                                        .font(.system(size: 11, design: .monospaced))
                                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                                        .frame(maxWidth: .infinity, alignment: .leading)
                                        .textSelection(.enabled)
                                        .id(idx)
                                }
                            }
                            .padding(10)
                        }
                        .frame(height: 120)
                        .background(
                            LiquidGlassPalette.consoleBackground,
                            in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(LiquidGlassPalette.hairline, lineWidth: 1)
                        )
                        .onChange(of: orchestrator.modelDownloadLogs.count) { _, newCount in
                            if newCount > 0 {
                                proxy.scrollTo(newCount - 1, anchor: .bottom)
                            }
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .flxCardStyle(FLXComfyCardStyle(tint: cardTint, padding: 14))
    }

    // MARK: - Footer Controls

    private var footerActionsView: some View {
        LiquidGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                if orchestrator.isDownloadingModel {
                    FLXButton(
                        AppStrings.text(.downloaderCancelDownloadButton, language: language),
                        systemImage: "xmark.circle",
                        role: .destructive,
                        variant: .outline
                    ) {
                        orchestrator.cancelModelDownload()
                    }
                }

                FLXButton(AppStrings.text(.downloaderCloseButton, language: language), variant: .outline) {
                    dismiss()
                }
                .keyboardShortcut(.cancelAction)

                Spacer()

                FLXButton(variant: .primary) {
                    Task {
                        await startDownload()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if orchestrator.isDownloadingModel {
                            FLXProgressView()
                                .controlSize(.mini)
                                .preferredColorScheme(.light)
                        } else {
                            Image(systemName: "arrow.down.to.line.compact")
                        }
                        Text(AppStrings.text(.downloaderStartButton, language: language))
                    }
                }
                .disabled(!isFormValid || orchestrator.isDownloadingModel || !isSessionReady)
                .keyboardShortcut(.defaultAction)
            }
        }
    }

    // MARK: - Helpers

    private func startDownload() async {
        let request = currentRequest
        errorMessage = nil
        didCompleteSuccessfully = false

        let secrets = SSHCommandBuilder.extractedSecrets(from: request)
        do {
            try await orchestrator.runModelDownload(request)
            didCompleteSuccessfully = true
        } catch let downloadError as ModelDownloadError {
            errorMessage = SSHCommandBuilder.redactedLogPreview(
                downloadError.localizedMessage(language: language),
                secrets: secrets
            )
        } catch {
            errorMessage = SSHCommandBuilder.redactedLogPreview(
                error.localizedDescription,
                secrets: secrets
            )
        }
    }
}

#if DEBUG
#Preview("Model Downloader") {
    ModelDownloaderSheet(
        orchestrator: ColabOrchestrator(
            settings: .default,
            autoOpenBrowserOnReady: false
        )
    )
    .flxTheme(.comfyColab)
    .preferredColorScheme(.dark)
}
#endif
