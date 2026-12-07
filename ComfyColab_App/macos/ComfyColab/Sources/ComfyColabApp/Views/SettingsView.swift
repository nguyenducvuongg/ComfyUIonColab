import ComfyColabCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator

    @State private var draftSettings: AppSettings
    @State private var portText: String
    @State private var idleMinutesText: String
    @State private var showSavedToast: Bool = false

    init(controller: AppController, orchestrator: ColabOrchestrator) {
        self.controller = controller
        self.orchestrator = orchestrator
        let current = orchestrator.settings
        _draftSettings = State(initialValue: current)
        _portText = State(initialValue: String(current.preferredLocalPort))
        _idleMinutesText = State(initialValue: String(current.idleStopMinutes))
    }

    private var language: AppLanguage {
        draftSettings.language
    }

    private var parsedPort: Int? {
        Int(portText.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private var parsedIdleMinutes: Int? {
        Int(idleMinutesText.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private var isSessionNameValid: Bool {
        AppSettings.isValidSessionName(draftSettings.sessionName.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private var isDrivePathValid: Bool {
        AppSettings.isValidDriveDataPath(draftSettings.driveDataPath.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    private var isPortValid: Bool {
        guard let parsedPort else { return false }
        return AppSettings.isValidLocalPort(parsedPort)
    }

    private var isIdleMinutesValid: Bool {
        guard let parsedIdleMinutes else { return false }
        return AppSettings.isValidIdleStopMinutes(parsedIdleMinutes)
    }

    private var isFormValid: Bool {
        isSessionNameValid && isDrivePathValid && isPortValid && isIdleMinutesValid
    }

    var body: some View {
        ZStack {
            LiquidGlassCanvasBackdrop(accentColor: LiquidGlassPalette.indigoAccent)

            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 16) {
                        disclosureCard
                        colabSectionCard
                        syncSectionCard
                        appAndSafetySectionCard
                    }
                    .padding(20)
                }

                Divider()
                    .overlay(LiquidGlassPalette.hairline)

                footerBar
                    .padding(.horizontal, 20)
                    .padding(.vertical, 14)
            }
        }
        .frame(width: 600, height: 660)
        .preferredColorScheme(.dark)
        .onAppear {
            syncDraft(from: orchestrator.settings)
        }
        .onChange(of: orchestrator.settings) { _, updated in
            syncDraft(from: updated)
        }
    }

    private func syncDraft(from settings: AppSettings) {
        draftSettings = settings
        portText = String(settings.preferredLocalPort)
        idleMinutesText = String(settings.idleStopMinutes)
    }

    private var disclosureCard: some View {
        HStack(alignment: .top, spacing: 10) {
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 16))
                .foregroundStyle(LiquidGlassPalette.amberAccent)
            Text(AppStrings.text(.paidColabDisclosure, language: language))
                .font(.system(size: 12.5))
                .foregroundStyle(LiquidGlassPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(14)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassCard(cornerRadius: 14, tint: LiquidGlassPalette.amberAccent)
    }

    private var colabSectionCard: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(AppStrings.text(.settingsColabSectionTitle, language: language))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

            labeledField(
                label: AppStrings.text(.settingsSessionName, language: language),
                errorText: isSessionNameValid
                    ? nil
                    : AppStrings.text(.settingsValidationInvalidSession, language: language)
            ) {
                TextField(AppSettings.defaultSessionName, text: $draftSettings.sessionName)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .monospaced))
            }

            labeledField(
                label: AppStrings.text(.settingsDriveDataPath, language: language),
                errorText: isDrivePathValid
                    ? nil
                    : AppStrings.text(.settingsValidationInvalidDrivePath, language: language)
            ) {
                TextField(AppSettings.defaultDriveDataPath, text: $draftSettings.driveDataPath)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .monospaced))
            }

            labeledField(
                label: AppStrings.text(.settingsPreferredLocalPort, language: language),
                errorText: isPortValid
                    ? nil
                    : AppStrings.text(.settingsValidationInvalidPort, language: language)
            ) {
                TextField("8188", text: $portText)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13, design: .monospaced))
            }

            labeledField(
                label: AppStrings.text(.settingsExtraArgs, language: language),
                errorText: nil
            ) {
                TextField(
                    AppStrings.text(.settingsExtraArgsPlaceholder, language: language),
                    text: $draftSettings.extraArgs
                )
                .textFieldStyle(.plain)
                .font(.system(size: 12.5, design: .monospaced))
            }
        }
        .padding(16)
        .elevatedCard(cornerRadius: 16)
    }

    private var syncSectionCard: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text(AppStrings.text(.settingsSyncSectionTitle, language: language))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

            Toggle(
                AppStrings.text(.settingsUpdateNodes, language: language),
                isOn: $draftSettings.updateNodes
            )
            Toggle(
                AppStrings.text(.settingsInstallVideoNodes, language: language),
                isOn: $draftSettings.installVideoNodes
            )
            Toggle(
                AppStrings.text(.settingsUseDriveBackup, language: language),
                isOn: $draftSettings.useDriveBackup
            )
            Toggle(
                AppStrings.text(.settingsOutputToInputSync, language: language),
                isOn: $draftSettings.enableOutputToInputSync
            )
        }
        .toggleStyle(.switch)
        .font(.system(size: 13))
        .foregroundStyle(LiquidGlassPalette.textPrimary)
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .elevatedCard(cornerRadius: 16)
    }

    private var appAndSafetySectionCard: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text(AppStrings.text(.settingsAppSectionTitle, language: language))
                .font(.system(size: 14, weight: .bold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)

            VStack(alignment: .leading, spacing: 6) {
                Text(AppStrings.text(.settingsOpenMode, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)

                Picker(AppStrings.text(.settingsOpenMode, language: language), selection: $draftSettings.openMode) {
                    Text(AppStrings.text(.settingsOpenModeExternal, language: language))
                        .tag(OpenMode.externalBrowser)
                    Text(AppStrings.text(.settingsOpenModeEmbedded, language: language))
                        .tag(OpenMode.embeddedWebView)
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }

            labeledField(
                label: AppStrings.text(.settingsIdleStopMinutes, language: language),
                errorText: isIdleMinutesValid
                    ? nil
                    : AppStrings.text(.settingsValidationInvalidIdle, language: language)
            ) {
                HStack(spacing: 10) {
                    TextField("20", text: $idleMinutesText)
                        .textFieldStyle(.plain)
                        .font(.system(size: 13, design: .monospaced))
                        .frame(width: 72)

                    Spacer()

                    HStack(spacing: 6) {
                        ForEach([0, 10, 20, 30, 60], id: \.self) { preset in
                            Button {
                                idleMinutesText = String(preset)
                            } label: {
                                Text(
                                    preset == 0
                                        ? AppStrings.text(.idleWatchdogDisabled, language: language)
                                        : "\(preset) \(AppStrings.text(.minutesUnit, language: language))"
                                )
                                .font(.system(size: 11, weight: .semibold).monospacedDigit())
                            }
                            .liquidGlassButton(
                                prominent: parsedIdleMinutes == preset,
                                tint: LiquidGlassPalette.indigoAccent
                            )
                        }
                    }
                }
            }

            VStack(alignment: .leading, spacing: 6) {
                Text(AppStrings.text(.settingsLanguage, language: language))
                    .font(.system(size: 12))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)

                Picker(AppStrings.text(.settingsLanguage, language: language), selection: $draftSettings.language) {
                    ForEach(AppLanguage.allCases, id: \.self) { lang in
                        Text(lang.displayName).tag(lang)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
            }
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .elevatedCard(cornerRadius: 16)
    }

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

    private var footerBar: some View {
        LiquidGlassContainer(spacing: 10) {
            HStack {
                Button {
                    resetToDefaults()
                } label: {
                    Text(AppStrings.text(.settingsResetButton, language: language))
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.slateAccent)

                Spacer()

                if showSavedToast {
                    Label(
                        AppStrings.text(.settingsSavedToast, language: language),
                        systemImage: "checkmark.circle.fill"
                    )
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                    .padding(.horizontal, 10)
                    .padding(.vertical, 5)
                    .liquidGlassPill(tint: LiquidGlassPalette.emeraldAccent)
                }

                Button {
                    saveChanges()
                } label: {
                    Text(AppStrings.text(.settingsSaveButton, language: language))
                }
                .liquidGlassButton(prominent: true, tint: LiquidGlassPalette.indigoAccent)
                .disabled(!isFormValid)
            }
        }
    }

    private func saveChanges() {
        guard isFormValid, let parsedPort, let parsedIdleMinutes else { return }
        var normalized = draftSettings
        normalized.sessionName = draftSettings.sessionName.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.driveDataPath = draftSettings.driveDataPath.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.preferredLocalPort = parsedPort
        normalized.idleStopMinutes = parsedIdleMinutes
        normalized.extraArgs = draftSettings.extraArgs.trimmingCharacters(in: .whitespacesAndNewlines)

        draftSettings = normalized
        controller.persistSettings(normalized)
        flashSavedToast()
    }

    private func resetToDefaults() {
        let defaults = AppSettings.default
        draftSettings = defaults
        portText = String(defaults.preferredLocalPort)
        idleMinutesText = String(defaults.idleStopMinutes)
        controller.persistSettings(defaults)
        flashSavedToast()
    }

    private func flashSavedToast() {
        showSavedToast = true
        Task { @MainActor in
            try? await Task.sleep(nanoseconds: 2_000_000_000)
            showSavedToast = false
        }
    }
}

#if DEBUG
#Preview("Settings") {
    let controller = AppController(
        orchestrator: ColabOrchestrator(
            settings: .default,
            autoOpenBrowserOnReady: false
        )
    )
    return SettingsView(
        controller: controller,
        orchestrator: controller.orchestrator
    )
        .preferredColorScheme(.dark)
}
#endif
