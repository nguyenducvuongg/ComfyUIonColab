import ComfyColabCore
import SwiftUI

struct SettingsView: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator
    @ObservedObject var updateService: AppUpdateService

    @State private var draftSettings: AppSettings
    @State private var portText: String
    @State private var idleMinutesText: String
    @State private var tailscaleAuthKeyInput: String = ""
    @State private var tailscaleKeyError: String?
    @State private var showSavedToast: Bool = false

    init(controller: AppController, orchestrator: ColabOrchestrator, updateService: AppUpdateService) {
        self.controller = controller
        self.orchestrator = orchestrator
        self.updateService = updateService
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

    private var isTailscaleHostnameValid: Bool {
        let trimmed = draftSettings.tailscaleHostname.trimmingCharacters(in: .whitespacesAndNewlines)
        return AppSettings.isValidTailscaleHostname(trimmed)
    }

    private var isFormValid: Bool {
        isSessionNameValid && isDrivePathValid && isPortValid && isIdleMinutesValid && isTailscaleHostnameValid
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
                        tailscaleSectionCard
                        appAndSafetySectionCard
                        updatesSectionCard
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
        .frame(width: 600, height: 710)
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
        FLXCard {
            HStack(alignment: .top, spacing: 10) {
                Image(systemName: "checkmark.seal.fill")
                    .font(.system(size: 16))
                    .foregroundStyle(LiquidGlassPalette.amberAccent)
                Text(AppStrings.text(.paidColabDisclosure, language: language))
                    .flxFont(.subheadline)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.amberAccent, padding: 14))
    }

    private var colabSectionCard: some View {
        FLXCard {
            FLXCardHeader {
                FLXCardTitle(AppStrings.text(.settingsColabSectionTitle, language: language))
            }

            FLXCardContent {
                VStack(alignment: .leading, spacing: FLXSpacing.md) {
                    FLXFormField {
                        FLXFieldLabel(AppStrings.text(.settingsSessionName, language: language)) {
                            FLXTextField(AppSettings.defaultSessionName, text: $draftSettings.sessionName)
                        }
                        if !isSessionNameValid {
                            FLXFormFieldError(AppStrings.text(.settingsValidationInvalidSession, language: language))
                        }
                    }

                    FLXFormField {
                        FLXFieldLabel(AppStrings.text(.settingsDriveDataPath, language: language)) {
                            FLXTextField(AppSettings.defaultDriveDataPath, text: $draftSettings.driveDataPath)
                        }
                        if !isDrivePathValid {
                            FLXFormFieldError(AppStrings.text(.settingsValidationInvalidDrivePath, language: language))
                        }
                    }

                    FLXFormField {
                        FLXFieldLabel(AppStrings.text(.settingsPreferredLocalPort, language: language)) {
                            FLXTextField("8188", text: $portText)
                                .monospacedDigit()
                        }
                        if !isPortValid {
                            FLXFormFieldError(AppStrings.text(.settingsValidationInvalidPort, language: language))
                        }
                    }

                    FLXFormField {
                        FLXFieldLabel(AppStrings.text(.settingsExtraArgs, language: language)) {
                            FLXTextField(
                                AppStrings.text(.settingsExtraArgsPlaceholder, language: language),
                                text: $draftSettings.extraArgs
                            )
                        }
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }

    private var syncSectionCard: some View {
        FLXCard {
            FLXCardHeader {
                FLXCardTitle(AppStrings.text(.settingsSyncSectionTitle, language: language))
            }

            FLXCardContent {
                VStack(alignment: .leading, spacing: FLXSpacing.sm) {
                    FLXFieldLabel(AppStrings.text(.bootProfileLabel, language: language)) {
                        HStack(spacing: 6) {
                            ForEach(BootProfile.selectableCases) { profile in
                                let active = (draftSettings.bootProfile == .custom ? BootProfile.inferred(from: draftSettings) : draftSettings.bootProfile) == profile
                                FLXButton(
                                    profile.title(language: language),
                                    variant: active ? .primary : .secondary
                                ) {
                                    draftSettings = profile.applying(to: draftSettings)
                                }
                                .controlSize(.small)
                            }
                        }
                    }

                    FLXToggle(
                        AppStrings.text(.settingsUpdateNodes, language: language),
                        isOn: Binding(
                            get: { draftSettings.updateNodes },
                            set: { val in
                                draftSettings.updateNodes = val
                                draftSettings.bootProfile = BootProfile.inferred(from: draftSettings)
                            }
                        )
                    )
                    FLXToggle(
                        AppStrings.text(.settingsInstallVideoNodes, language: language),
                        isOn: Binding(
                            get: { draftSettings.installVideoNodes },
                            set: { val in
                                draftSettings.installVideoNodes = val
                                draftSettings.bootProfile = BootProfile.inferred(from: draftSettings)
                            }
                        )
                    )
                    FLXToggle(
                        AppStrings.text(.settingsUseDriveBackup, language: language),
                        isOn: Binding(
                            get: { draftSettings.useDriveBackup },
                            set: { val in
                                draftSettings.useDriveBackup = val
                                draftSettings.bootProfile = BootProfile.inferred(from: draftSettings)
                            }
                        )
                    )
                    FLXToggle(
                        AppStrings.text(.settingsOutputToInputSync, language: language),
                        isOn: $draftSettings.enableOutputToInputSync
                    )
                    VStack(alignment: .leading, spacing: 3) {
                        FLXToggle(
                            AppStrings.text(.settingsInstallComfyReel, language: language),
                            isOn: Binding(
                                get: { draftSettings.installComfyReel },
                                set: { val in
                                    draftSettings.installComfyReel = val
                                    draftSettings.bootProfile = BootProfile.inferred(from: draftSettings)
                                }
                            )
                        )
                        Text(AppStrings.text(.settingsInstallComfyReelNote, language: language))
                            .font(.system(size: 11))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                            .padding(.leading, 20)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    Divider().overlay(LiquidGlassPalette.borderSubtle)

                    FLXFieldLabel(AppStrings.text(.vramPresetLabel, language: language)) {
                        Picker(AppStrings.text(.vramPresetLabel, language: language), selection: $draftSettings.vramPreset) {
                            ForEach(VRAMOptimizationPreset.allCases) { preset in
                                Text(preset.title(language: language)).tag(preset)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }

                    FLXToggle(
                        AppStrings.text(.sageAttentionToggle, language: language),
                        isOn: $draftSettings.enableSageAttention
                    )
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }

    private var tailscaleSectionCard: some View {
        FLXCard {
            FLXCardHeader {
                HStack {
                    FLXCardTitle(AppStrings.text(.settingsTailscaleSectionTitle, language: language))
                    Spacer()
                    if orchestrator.hasTailscaleAuthKey {
                        FLXBadge(AppStrings.text(.settingsTailscaleKeySavedBadge, language: language), variant: .secondary)
                    }
                }
            }

            FLXCardContent {
                VStack(alignment: .leading, spacing: FLXSpacing.md) {
                    VStack(alignment: .leading, spacing: 3) {
                        FLXToggle(
                            AppStrings.text(.settingsTailscaleEnable, language: language),
                            isOn: $draftSettings.enableTailscaleHybrid
                        )
                        Text(AppStrings.text(.settingsTailscaleEnableNote, language: language))
                            .font(.system(size: 11))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                            .padding(.leading, 20)
                            .fixedSize(horizontal: false, vertical: true)
                    }

                    FLXFormField {
                        FLXFieldLabel(AppStrings.text(.settingsTailscaleHostname, language: language)) {
                            FLXTextField(AppSettings.defaultTailscaleHostname, text: $draftSettings.tailscaleHostname)
                        }
                        if !isTailscaleHostnameValid {
                            FLXFormFieldError(AppStrings.text(.settingsTailscaleHostnameValidation, language: language))
                        }
                    }

                    FLXFormField {
                        FLXFieldLabel(AppStrings.text(.settingsTailscaleAuthKey, language: language)) {
                            HStack(spacing: 8) {
                                FLXSecureField(
                                    AppStrings.text(.settingsTailscaleAuthKeyPlaceholder, language: language),
                                    text: $tailscaleAuthKeyInput
                                )
                                if orchestrator.hasTailscaleAuthKey {
                                    FLXButton(
                                        AppStrings.text(.settingsTailscaleClearKeyButton, language: language),
                                        variant: .outline
                                    ) {
                                        do {
                                            try orchestrator.clearTailscaleAuthKey()
                                            tailscaleAuthKeyInput = ""
                                            tailscaleKeyError = nil
                                        } catch {
                                            tailscaleKeyError = error.localizedDescription
                                        }
                                    }
                                    .controlSize(.small)
                                }
                            }
                        }
                        Text(AppStrings.text(.settingsTailscaleAuthKeyNote, language: language))
                            .font(.system(size: 11))
                            .foregroundStyle(LiquidGlassPalette.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                        if let tailscaleKeyError {
                            FLXFormFieldError(tailscaleKeyError)
                        }
                    }

                    FLXToggle(
                        AppStrings.text(.settingsPreferTailscaleURL, language: language),
                        isOn: $draftSettings.preferTailscaleWorkspaceURL
                    )

                    if orchestrator.hasTailscaleAuthKey && !draftSettings.enableTailscaleHybrid {
                        HStack(spacing: 6) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 11))
                                .foregroundStyle(LiquidGlassPalette.amberAccent)
                            Text(AppStrings.text(.settingsTailscaleSavedButDisabledHint, language: language))
                                .font(.system(size: 11))
                                .foregroundStyle(LiquidGlassPalette.amberAccent)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        .padding(8)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(LiquidGlassPalette.amberAccent.opacity(0.08), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.cyanAccent, padding: 16))
    }

    private var appAndSafetySectionCard: some View {
        FLXCard {
            FLXCardHeader {
                FLXCardTitle(AppStrings.text(.settingsAppSectionTitle, language: language))
            }

            FLXCardContent {
                VStack(alignment: .leading, spacing: FLXSpacing.lg) {
                    FLXFieldLabel(AppStrings.text(.settingsOpenMode, language: language)) {
                        Picker(AppStrings.text(.settingsOpenMode, language: language), selection: $draftSettings.openMode) {
                            Text(AppStrings.text(.settingsOpenModeExternal, language: language))
                                .tag(OpenMode.externalBrowser)
                            Text(AppStrings.text(.settingsOpenModeEmbedded, language: language))
                                .tag(OpenMode.embeddedWebView)
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }

                    FLXFormField {
                        FLXFieldLabel(AppStrings.text(.settingsIdleStopMinutes, language: language)) {
                            HStack(spacing: 10) {
                                FLXTextField("20", text: $idleMinutesText)
                                    .monospacedDigit()
                                    .frame(width: 72)

                                Spacer()

                                HStack(spacing: 6) {
                                    ForEach([0, 10, 20, 30, 60], id: \.self) { preset in
                                        let label = preset == 0
                                            ? AppStrings.text(.idleWatchdogDisabled, language: language)
                                            : "\(preset) \(AppStrings.text(.minutesUnit, language: language))"
                                        FLXButton(
                                            label,
                                            variant: parsedIdleMinutes == preset ? .primary : .secondary
                                        ) {
                                            idleMinutesText = String(preset)
                                        }
                                        .controlSize(.small)
                                        .monospacedDigit()
                                    }
                                }
                            }
                        }
                        if !isIdleMinutesValid {
                            FLXFormFieldError(AppStrings.text(.settingsValidationInvalidIdle, language: language))
                        }
                    }

                    FLXFieldLabel(AppStrings.text(.settingsLanguage, language: language)) {
                        Picker(AppStrings.text(.settingsLanguage, language: language), selection: $draftSettings.language) {
                            ForEach(AppLanguage.allCases, id: \.self) { lang in
                                Text(lang.displayName).tag(lang)
                            }
                        }
                        .pickerStyle(.segmented)
                        .labelsHidden()
                    }
                }
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }

    private var updatesSectionCard: some View {
        FLXCard {
            FLXCardHeader {
                HStack {
                    FLXCardTitle(AppStrings.text(.updateSectionTitle, language: language))
                    Spacer()
                    FLXBadge("v\(AppUpdateService.currentBundleVersionString)", variant: .secondary)
                        .monospacedDigit()
                }
            }

            FLXCardContent {
                VStack(alignment: .leading, spacing: FLXSpacing.md) {
                    FLXToggle(
                        AppStrings.text(.updateAutoCheckToggle, language: language),
                        isOn: $draftSettings.autoCheckForUpdates
                    )

                    HStack(spacing: 10) {
                        Group {
                            if let release = updateService.availableRelease {
                                Label(
                                    "\(AppStrings.text(.updateBadgeShort, language: language)): v\(release.version.description)",
                                    systemImage: "arrow.down.circle.fill"
                                )
                                .foregroundStyle(LiquidGlassPalette.cyanAccent)
                            } else if case .upToDate = updateService.state {
                                Label(
                                    AppStrings.text(.updateUpToDateStatus, language: language),
                                    systemImage: "checkmark.circle.fill"
                                )
                                .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                            } else {
                                Text("\(AppStrings.text(.updateCurrentVersionLabel, language: language)): v\(AppUpdateService.currentBundleVersionString)")
                                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                            }
                        }
                        .flxFont(.footnote, weight: .medium)
                        .lineLimit(1)

                        Spacer()

                        FLXButton(
                            AppStrings.text(.updateCheckButton, language: language),
                            systemImage: "arrow.triangle.2.circlepath",
                            variant: .outline
                        ) {
                            controller.openUpdateChecker(triggerCheck: true)
                        }
                        .controlSize(.small)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }

    private var footerBar: some View {
        LiquidGlassContainer(spacing: 10) {
            HStack {
                FLXButton(AppStrings.text(.settingsResetButton, language: language), variant: .outline) {
                    resetToDefaults()
                }

                Spacer()

                if showSavedToast {
                    FLXBadge(AppStrings.text(.settingsSavedToast, language: language), variant: .secondary)
                }

                FLXButton(AppStrings.text(.settingsSaveButton, language: language), variant: .primary) {
                    saveChanges()
                }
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
        normalized.tailscaleHostname = draftSettings.tailscaleHostname.trimmingCharacters(in: .whitespacesAndNewlines)
        normalized.extraArgs = draftSettings.extraArgs.trimmingCharacters(in: .whitespacesAndNewlines)

        let pendingKey = tailscaleAuthKeyInput.trimmingCharacters(in: .whitespacesAndNewlines)
        if !pendingKey.isEmpty {
            do {
                try orchestrator.saveTailscaleAuthKey(pendingKey)
                normalized.enableTailscaleHybrid = true
                tailscaleAuthKeyInput = ""
                tailscaleKeyError = nil
            } catch {
                tailscaleKeyError = error.localizedDescription
            }
        }

        draftSettings = normalized
        controller.persistSettings(normalized)
        flashSavedToast()
    }

    private func resetToDefaults() {
        let defaults = AppSettings.default
        draftSettings = defaults
        portText = String(defaults.preferredLocalPort)
        idleMinutesText = String(defaults.idleStopMinutes)
        tailscaleAuthKeyInput = ""
        tailscaleKeyError = nil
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
        orchestrator: controller.orchestrator,
        updateService: controller.updateService
    )
        .flxTheme(.comfyColab)
        .preferredColorScheme(.dark)
}
#endif
