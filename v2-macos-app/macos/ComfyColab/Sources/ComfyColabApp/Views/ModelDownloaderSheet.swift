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
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                Text(AppStrings.text(.downloaderSubtitle, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }

            Spacer()

            if !isSessionReady {
                Text(AppStrings.text(.downloaderSessionNotReadyNote, language: language))
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.amberAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .liquidGlassPill(tint: LiquidGlassPalette.amberAccent)
            }
        }
    }

    // MARK: - Mode Selector

    private var modeCard: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(AppStrings.text(.downloaderModeLabel, language: language))
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textSecondary)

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
        .padding(16)
        .liquidGlassCard(cornerRadius: 16)
    }

    // MARK: - Single URL Mode

    private var singleModeCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            labeledField(
                label: AppStrings.text(.downloaderUrlLabel, language: language),
                errorText: (!trimmedURL.isEmpty && !isSingleURLValid)
                    ? AppStrings.text(.downloaderValidationInvalidUrl, language: language)
                    : nil
            ) {
                HStack(spacing: 8) {
                    TextField(
                        AppStrings.text(.downloaderUrlPlaceholder, language: language),
                        text: $urlInput
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5, design: .monospaced))
                    .disabled(orchestrator.isDownloadingModel)

                    Button {
                        if let pasted = NSPasteboard.general.string(forType: .string) {
                            urlInput = pasted.trimmingCharacters(in: .whitespacesAndNewlines)
                        }
                    } label: {
                        Image(systemName: "doc.on.clipboard")
                            .font(.system(size: 12, weight: .semibold))
                    }
                    .buttonStyle(.plain)
                    .foregroundStyle(LiquidGlassPalette.cyanAccent)
                    .disabled(orchestrator.isDownloadingModel)
                    .help(AppStrings.text(.colabAuthPasteButton, language: language))
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(AppStrings.text(.downloaderFolderLabel, language: language))
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)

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
                labeledField(
                    label: AppStrings.text(.downloaderCustomFolderLabel, language: language),
                    errorText: !isFolderValid
                        ? AppStrings.text(.downloaderValidationInvalidFolder, language: language)
                        : nil
                ) {
                    TextField(
                        AppStrings.text(.downloaderCustomFolderPlaceholder, language: language),
                        text: $customFolderInput
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5, design: .monospaced))
                    .disabled(orchestrator.isDownloadingModel)
                }
            }

            labeledField(
                label: AppStrings.text(.downloaderCustomFilenameLabel, language: language),
                errorText: !isFilenameValid
                    ? AppStrings.text(.downloaderValidationInvalidFilename, language: language)
                    : nil
            ) {
                TextField(
                    AppStrings.text(.downloaderCustomFilenamePlaceholder, language: language),
                    text: $customFilenameInput
                )
                .textFieldStyle(.plain)
                .font(.system(size: 12.5, design: .monospaced))
                .disabled(orchestrator.isDownloadingModel)
            }
        }
        .padding(16)
        .elevatedCard(cornerRadius: 16)
    }

    // MARK: - Batch Multi-Line Mode

    private var batchModeCard: some View {
        let trimmedBatch = batchTextInput.trimmingCharacters(in: .whitespacesAndNewlines)
        let showBatchError = !trimmedBatch.isEmpty && batchEntryCount == 0

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Text(AppStrings.text(.downloaderModeBatch, language: language))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                Spacer()

                if batchEntryCount > 0 {
                    Text("\(batchEntryCount) URL")
                        .font(.system(size: 11, weight: .semibold).monospacedDigit())
                        .foregroundStyle(LiquidGlassPalette.cyanAccent)
                        .padding(.horizontal, 8)
                        .padding(.vertical, 3)
                        .liquidGlassPill(tint: LiquidGlassPalette.cyanAccent)
                }
            }

            Text(AppStrings.text(.downloaderBatchHelp, language: language))
                .font(.system(size: 11.5))
                .foregroundStyle(LiquidGlassPalette.textSecondary)

            ZStack(alignment: .topLeading) {
                if batchTextInput.isEmpty {
                    Text(AppStrings.text(.downloaderBatchPlaceholder, language: language))
                        .font(.system(size: 12, design: .monospaced))
                        .foregroundStyle(LiquidGlassPalette.textTertiary)
                        .padding(.horizontal, 12)
                        .padding(.vertical, 10)
                        .allowsHitTesting(false)
                }

                TextEditor(text: $batchTextInput)
                    .font(.system(size: 12, design: .monospaced))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                    .scrollContentBackground(.hidden)
                    .padding(6)
                    .disabled(orchestrator.isDownloadingModel)
            }
            .frame(minHeight: 150, maxHeight: 190)
            .background(
                LiquidGlassPalette.consoleBackground,
                in: RoundedRectangle(cornerRadius: 10, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 10, style: .continuous)
                    .strokeBorder(
                        showBatchError
                            ? LiquidGlassPalette.redAccent.opacity(0.65)
                            : LiquidGlassPalette.hairline,
                        lineWidth: 1
                    )
            )

            if showBatchError {
                Text(AppStrings.text(.downloaderValidationEmptyBatch, language: language))
                    .font(.system(size: 11))
                    .foregroundStyle(LiquidGlassPalette.redAccent)
            }
        }
        .padding(16)
        .elevatedCard(cornerRadius: 16)
    }

    // MARK: - Credentials & Options

    private var credentialsAndOptionsCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(AppStrings.text(.downloaderCredentialsTitle, language: language))
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

            HStack(spacing: 12) {
                labeledField(
                    label: AppStrings.text(.downloaderCivitaiKeyLabel, language: language),
                    errorText: nil
                ) {
                    SecureField(
                        AppStrings.text(.downloaderCivitaiKeyPlaceholder, language: language),
                        text: $civitaiKeyInput
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5, design: .monospaced))
                    .disabled(orchestrator.isDownloadingModel)
                }

                labeledField(
                    label: AppStrings.text(.downloaderHfTokenLabel, language: language),
                    errorText: nil
                ) {
                    SecureField(
                        AppStrings.text(.downloaderHfTokenPlaceholder, language: language),
                        text: $hfTokenInput
                    )
                    .textFieldStyle(.plain)
                    .font(.system(size: 12.5, design: .monospaced))
                    .disabled(orchestrator.isDownloadingModel)
                }
            }

            HStack(spacing: 8) {
                Image(systemName: "lock.shield.fill")
                    .font(.system(size: 11.5))
                    .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                Text(AppStrings.text(.downloaderTokenRedactedNote, language: language))
                    .font(.system(size: 11.5))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
            }

            Toggle(
                AppStrings.text(.downloaderSkipExisting, language: language),
                isOn: $skipExisting
            )
            .toggleStyle(.switch)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(LiquidGlassPalette.textPrimary)
            .disabled(orchestrator.isDownloadingModel)
        }
        .padding(16)
        .elevatedCard(cornerRadius: 16)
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

        return VStack(alignment: .leading, spacing: 10) {
            if orchestrator.isDownloadingModel {
                HStack(spacing: 10) {
                    ProgressView()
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
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .elevatedCard(cornerRadius: 16, tint: cardTint)
    }

    // MARK: - Footer Controls

    private var footerActionsView: some View {
        LiquidGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                if orchestrator.isDownloadingModel {
                    Button {
                        orchestrator.cancelModelDownload()
                    } label: {
                        Label(
                            AppStrings.text(.downloaderCancelDownloadButton, language: language),
                            systemImage: "xmark.circle"
                        )
                    }
                    .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.redAccent)
                }

                Button {
                    dismiss()
                } label: {
                    Text(AppStrings.text(.downloaderCloseButton, language: language))
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.slateAccent)
                .keyboardShortcut(.cancelAction)

                Spacer()

                Button {
                    Task {
                        await startDownload()
                    }
                } label: {
                    HStack(spacing: 6) {
                        if orchestrator.isDownloadingModel {
                            ProgressView()
                                .controlSize(.mini)
                        } else {
                            Image(systemName: "arrow.down.to.line.compact")
                        }
                        Text(AppStrings.text(.downloaderStartButton, language: language))
                    }
                }
                .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.indigoAccent)
                .disabled(!isFormValid || orchestrator.isDownloadingModel || !isSessionReady)
                .keyboardShortcut(.defaultAction)
            }
        }
    }

    // MARK: - Helpers

    private func labeledField<Content: View>(
        label: String,
        errorText: String?,
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(label)
                .font(.system(size: 12, weight: .medium))
                .foregroundStyle(LiquidGlassPalette.textSecondary)

            content()
                .foregroundStyle(LiquidGlassPalette.textPrimary)
                .padding(.horizontal, 11)
                .padding(.vertical, 8)
                .background(
                    LiquidGlassPalette.consoleBackground,
                    in: RoundedRectangle(cornerRadius: 9, style: .continuous)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 9, style: .continuous)
                        .strokeBorder(
                            errorText == nil
                                ? LiquidGlassPalette.hairline
                                : LiquidGlassPalette.redAccent.opacity(0.65),
                            lineWidth: 1
                        )
                )

            if let errorText {
                Text(errorText)
                    .font(.system(size: 11))
                    .foregroundStyle(LiquidGlassPalette.redAccent)
            }
        }
    }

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
    .preferredColorScheme(.dark)
}
#endif
