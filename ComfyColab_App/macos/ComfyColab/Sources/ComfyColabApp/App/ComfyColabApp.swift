import AppKit
import Combine
import ComfyColabCore
import SwiftUI

enum DashboardSection: String, CaseIterable, Hashable, Identifiable {
    case overview
    case workspace
    case drive
    case account
    case logs

    var id: String { rawValue }

    var symbolName: String {
        switch self {
        case .overview:
            return "gauge.with.dots.needle.33percent"
        case .workspace:
            return "macwindow"
        case .drive:
            return "externaldrive.connected.to.line.below"
        case .account:
            return "person.crop.circle.badge.checkmark"
        case .logs:
            return "terminal"
        }
    }

    func title(language: AppLanguage) -> String {
        switch self {
        case .overview:
            return AppStrings.text(.navOverview, language: language)
        case .workspace:
            return AppStrings.text(.navWorkspace, language: language)
        case .drive:
            return AppStrings.text(.navDrive, language: language)
        case .account:
            return AppStrings.text(.navAccount, language: language)
        case .logs:
            return AppStrings.text(.navLogs, language: language)
        }
    }
}

/// Bridges `IdleWatchdog` into `ColabOrchestrator` while dispatching macOS `UNUserNotificationCenter` alerts.
@MainActor
private final class NotifyingIdleWatchdogAdapter: IdleWatchdogMonitoring {
    let watchdog: IdleWatchdog
    var languageProvider: () -> AppLanguage
    var onStateUpdated: (@MainActor () -> Void)?

    init(watchdog: IdleWatchdog, languageProvider: @escaping () -> AppLanguage) {
        self.watchdog = watchdog
        self.languageProvider = languageProvider
    }

    func configure(
        idleStopMinutes: Int,
        onWarning: @escaping @MainActor (TimeInterval) -> Void,
        onTimeout: @escaping @MainActor () -> Void
    ) {
        watchdog.configure(
            idleStopMinutes: idleStopMinutes,
            onWarning: { [weak self] remaining in
                if let self {
                    let lang = self.languageProvider()
                    AppNotificationDispatcher.postNotification(
                        identifier: "com.comfycolab.idle-warning",
                        title: AppStrings.text(.idleWarningNotificationTitle, language: lang),
                        body: AppStrings.text(.idleWarningNotificationBody, language: lang)
                    )
                }
                onWarning(remaining)
            },
            onTimeout: { [weak self] in
                if let self {
                    let lang = self.languageProvider()
                    AppNotificationDispatcher.postNotification(
                        identifier: "com.comfycolab.idle-autostop",
                        title: AppStrings.text(.idleAutoStopNotificationTitle, language: lang),
                        body: AppStrings.text(.idleAutoStopNotificationBody, language: lang)
                    )
                }
                onTimeout()
            }
        )
        onStateUpdated?()
    }

    func updateLimitMinutes(_ minutes: Int) {
        watchdog.updateLimitMinutes(minutes)
        onStateUpdated?()
    }

    func pause() {
        watchdog.pause()
        onStateUpdated?()
    }

    func resume() {
        watchdog.resume()
        onStateUpdated?()
    }

    func recordSnapshot(_ snapshot: TelemetrySnapshot, isReconnecting: Bool) {
        watchdog.recordSnapshot(snapshot, isReconnecting: isReconnecting)
        onStateUpdated?()
    }

    func reset() {
        watchdog.reset()
        onStateUpdated?()
    }
}

/// Application-wide container owning `ComfyColabCore` services and derived live UI state.
@MainActor
final class AppController: ObservableObject {
    let preFlightService: PreFlightService
    let telemetryService: TelemetryService
    let idleWatchdog: IdleWatchdog
    let updateService: AppUpdateService
    private let watchdogAdapter: NotifyingIdleWatchdogAdapter
    let orchestrator: ColabOrchestrator

    @Published var selectedSection: DashboardSection = .overview
    @Published private(set) var readySince: Date?
    @Published private(set) var idleSecondsObserved: TimeInterval = 0
    @Published private(set) var isIdlePaused: Bool = false
    @Published var isRepairingPreFlight: Bool = false
    @Published var preFlightActionError: String?
    @Published var isShowingUpdateSheet: Bool = false

    private var cancellables: Set<AnyCancellable> = []
    private var didBootstrapInitialScan = false
    private var openDashboardHandler: (@MainActor () -> Void)?

    init(
        orchestrator customOrchestrator: ColabOrchestrator? = nil,
        updateService customUpdateService: AppUpdateService? = nil
    ) {
        let preFlight = PreFlightService()
        let telemetry = TelemetryService()
        let watchdog = IdleWatchdog()
        let initialSettings = customOrchestrator?.settings ?? AppSettings.load()

        let adapter = NotifyingIdleWatchdogAdapter(watchdog: watchdog) {
            initialSettings.language
        }

        let orchestrator = customOrchestrator ?? ColabOrchestrator(
            settings: initialSettings,
            preFlightService: preFlight,
            telemetryMonitor: telemetry,
            idleWatchdog: adapter
        )

        self.preFlightService = preFlight
        self.telemetryService = telemetry
        self.idleWatchdog = watchdog
        self.updateService = customUpdateService ?? AppUpdateService()
        self.watchdogAdapter = adapter
        self.orchestrator = orchestrator

        adapter.languageProvider = { [weak orchestrator] in
            orchestrator?.settings.language ?? .vi
        }
        adapter.onStateUpdated = { [weak self] in
            self?.syncWatchdogMetrics()
        }

        if customOrchestrator == nil {
            orchestrator.refreshPreFlight()
        }
        bindOrchestratorState()
    }

    func registerOpenDashboardHandler(_ handler: @escaping @MainActor () -> Void) {
        openDashboardHandler = handler
    }

    func performInitialDiscoveryIfNeeded() async {
        guard !didBootstrapInitialScan else { return }
        didBootstrapInitialScan = true
        orchestrator.refreshPreFlight()
        await orchestrator.refreshAuthStatus()
        await orchestrator.checkExistingSessions()
        if orchestrator.settings.autoCheckForUpdates {
            Task { [weak self] in
                guard let self else { return }
                await self.updateService.checkForUpdates(
                    userInitiated: false,
                    language: self.orchestrator.settings.language
                )
            }
        }
    }

    func openUpdateChecker(triggerCheck: Bool = true) {
        if let openDashboardHandler {
            openDashboardHandler()
        } else {
            activateMainDashboardWindow()
        }
        isShowingUpdateSheet = true
        guard triggerCheck else { return }

        switch updateService.state {
        case .checking, .downloading, .installing:
            return
        default:
            let language = orchestrator.settings.language
            Task { [weak self] in
                guard let self else { return }
                await self.updateService.checkForUpdates(userInitiated: true, language: language)
            }
        }
    }

    func openComfyUI() {
        if orchestrator.settings.openMode == .embeddedWebView {
            selectedSection = .workspace
            if let openDashboardHandler {
                openDashboardHandler()
            } else {
                activateMainDashboardWindow()
            }
        } else {
            orchestrator.openComfyUIInBrowser()
        }
    }

    func activateMainDashboardWindow() {
        NSApp.activate(ignoringOtherApps: true)
        if let window = existingDashboardWindow() {
            if window.isMiniaturized {
                window.deminiaturize(nil)
            }
            window.makeKeyAndOrderFront(nil)
        }
    }

    func existingDashboardWindow() -> NSWindow? {
        NSApp.windows.first { window in
            guard !(window is NSPanel), window.canBecomeMain else { return false }
            guard window.isVisible || window.isMiniaturized else { return false }
            let rawID = window.identifier?.rawValue ?? ""
            return !rawID.localizedCaseInsensitiveContains("settings")
        }
    }

    func persistSettings(_ newSettings: AppSettings) {
        let idleChanged = orchestrator.settings.idleStopMinutes != newSettings.idleStopMinutes
        orchestrator.settings = newSettings
        newSettings.save()
        if idleChanged {
            orchestrator.refreshIdleWatchdogConfiguration()
            idleSecondsObserved = idleWatchdog.idleSeconds
        }
    }

    func repairAllPreFlightPrerequisites() async {
        guard !isRepairingPreFlight else { return }
        isRepairingPreFlight = true
        preFlightActionError = nil
        defer { isRepairingPreFlight = false }

        orchestrator.refreshPreFlight()
        guard let report = orchestrator.preFlightReport else { return }

        var capturedError: Error?

        if !report.hasSSHKey {
            do {
                _ = try await preFlightService.ensureEd25519KeyAsync()
            } catch {
                capturedError = error
            }
        }
        if !report.updateCheckDisabled {
            do {
                try preFlightService.ensureSettingsDisableUpdateCheck()
            } catch {
                capturedError = capturedError ?? error
            }
        }
        if report.colabBinaryURL == nil {
            do {
                _ = try await preFlightService.installColabCLI()
            } catch {
                capturedError = capturedError ?? error
            }
        }

        orchestrator.refreshPreFlight()

        if let appError = capturedError as? AppError {
            preFlightActionError = appError.localizedMessage(language: orchestrator.settings.language)
        } else if let capturedError {
            preFlightActionError = capturedError.localizedDescription
        }
    }

    func installColabCLIOnly() async {
        guard !isRepairingPreFlight else { return }
        isRepairingPreFlight = true
        preFlightActionError = nil
        defer { isRepairingPreFlight = false }

        do {
            _ = try await preFlightService.installColabCLI()
            orchestrator.refreshPreFlight()
        } catch let appError as AppError {
            preFlightActionError = appError.localizedMessage(language: orchestrator.settings.language)
        } catch {
            preFlightActionError = error.localizedDescription
        }
    }

    func generateSSHKeyOnly() {
        preFlightActionError = nil
        Task {
            do {
                _ = try await preFlightService.ensureEd25519KeyAsync()
                orchestrator.refreshPreFlight()
            } catch let appError as AppError {
                preFlightActionError = appError.localizedMessage(language: orchestrator.settings.language)
            } catch {
                preFlightActionError = error.localizedDescription
            }
        }
    }

    func applyCLISettingsOnly() {
        preFlightActionError = nil
        do {
            try preFlightService.ensureSettingsDisableUpdateCheck()
            orchestrator.refreshPreFlight()
        } catch let appError as AppError {
            preFlightActionError = appError.localizedMessage(language: orchestrator.settings.language)
        } catch {
            preFlightActionError = error.localizedDescription
        }
    }

    private func syncWatchdogMetrics() {
        idleSecondsObserved = idleWatchdog.idleSeconds
        if case .reconnecting = orchestrator.state {
            isIdlePaused = true
        } else {
            isIdlePaused = idleWatchdog.isPaused
        }
    }

    private func bindOrchestratorState() {
        orchestrator.$state
            .sink { [weak self] newState in
                guard let self else { return }
                switch newState {
                case .ready:
                    if self.readySince == nil {
                        self.readySince = Date()
                    }
                    self.isIdlePaused = self.idleWatchdog.isPaused
                case .waitingForColabAuth, .waitingForDriveAuth:
                    self.isIdlePaused = self.idleWatchdog.isPaused
                    self.openDashboardHandler?()
                case .reconnecting:
                    self.isIdlePaused = true
                case .idle, .stopping, .error:
                    self.readySince = nil
                    self.idleSecondsObserved = 0
                    self.isIdlePaused = false
                default:
                    self.isIdlePaused = self.idleWatchdog.isPaused
                }
            }
            .store(in: &cancellables)

        orchestrator.onTrainingCompleted = { [weak orchestrator] exportedLora in
            let lang = orchestrator?.settings.language ?? .vi
            let body: String
            if let exportedLora, !exportedLora.isEmpty {
                body = "\(AppStrings.text(.trainingExportedLoraLabel, language: lang)): \(exportedLora)"
            } else {
                body = AppStrings.text(.trainingGuardBannerTitle, language: lang)
            }
            AppNotificationDispatcher.postNotification(
                identifier: "com.comfycolab.training-completed",
                title: AppStrings.text(.trainingStatusCompleted, language: lang),
                body: body
            )
        }
    }
}

@main
struct ComfyColabApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    @StateObject private var controller = AppController()
    @Environment(\.openWindow) private var openWindow

    private func showOrOpenDashboard() {
        if controller.existingDashboardWindow() == nil {
            openWindow(id: "dashboard")
        }
        controller.activateMainDashboardWindow()
    }

    var body: some Scene {
        Window(
            AppStrings.text(.appName, language: controller.orchestrator.settings.language),
            id: "dashboard"
        ) {
            DashboardView(
                controller: controller,
                orchestrator: controller.orchestrator,
                updateService: controller.updateService
            )
                .flxTheme(.comfyColab)
                .preferredColorScheme(.dark)
                .frame(minWidth: 960, minHeight: 680)
                .task {
                    let openAction: @MainActor () -> Void = {
                        showOrOpenDashboard()
                    }
                    controller.registerOpenDashboardHandler(openAction)
                    appDelegate.bind(orchestrator: controller.orchestrator, openDashboard: openAction)
                    await controller.performInitialDiscoveryIfNeeded()
                }
        }
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 1180, height: 780)
        .commands {
            CommandGroup(after: .appInfo) {
                Button(AppStrings.text(.updateMenuButton, language: controller.orchestrator.settings.language)) {
                    controller.openUpdateChecker(triggerCheck: true)
                }
            }
        }

        Window(
            AppStrings.text(.comfyReelPopoutWindowTitle, language: controller.orchestrator.settings.language),
            id: "comfyreel"
        ) {
            ComfyReelPopoutView(orchestrator: controller.orchestrator)
                .flxTheme(.comfyColab)
                .preferredColorScheme(.dark)
                .frame(minWidth: 720, minHeight: 540)
        }
        .windowToolbarStyle(.unified(showsTitle: false))
        .defaultSize(width: 980, height: 700)

        Settings {
            SettingsView(
                controller: controller,
                orchestrator: controller.orchestrator,
                updateService: controller.updateService
            )
                .flxTheme(.comfyColab)
                .preferredColorScheme(.dark)
        }

        MenuBarExtra {
            MenuBarView(
                controller: controller,
                orchestrator: controller.orchestrator,
                updateService: controller.updateService,
                openDashboard: showOrOpenDashboard
            )
            .flxTheme(.comfyColab)
            .preferredColorScheme(.dark)
        } label: {
            MenuBarStatusLabel(orchestrator: controller.orchestrator)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
private struct MenuBarStatusLabel: View {
    @ObservedObject var orchestrator: ColabOrchestrator

    private static let menuBarLogoImage: NSImage? = {
        guard let source = NSImage(named: NSImage.Name("BrandAvatar"))
            ?? Bundle.main.image(forResource: NSImage.Name("BrandAvatar"))
            ?? NSImage(named: NSImage.Name("AppIcon"))
            ?? Bundle.main.image(forResource: NSImage.Name("AppIcon")) else {
            return nil
        }
        let targetSize = NSSize(width: 18, height: 18)
        let rendered = NSImage(size: targetSize, flipped: false) { rect in
            let path = NSBezierPath(roundedRect: rect, xRadius: 4, yRadius: 4)
            path.addClip()
            source.draw(
                in: rect,
                from: .zero,
                operation: .sourceOver,
                fraction: 1.0
            )
            return true
        }
        rendered.isTemplate = false
        return rendered
    }()

    var body: some View {
        HStack(spacing: 5) {
            if let logo = Self.menuBarLogoImage {
                Image(nsImage: logo)
                    .renderingMode(.original)
            } else {
                Image(systemName: iconName)
            }
            if let badge = compactLabel {
                Text(badge)
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
            }
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel(
            "\(AppStrings.text(.appName, language: orchestrator.settings.language)): \(orchestrator.state.localizedStatusTitle(language: orchestrator.settings.language))"
        )
    }

    private var iconName: String {
        switch orchestrator.state {
        case .ready:
            return "bolt.horizontal.circle.fill"
        case .reconnecting:
            return "wifi.exclamationmark"
        case .error:
            return "exclamationmark.triangle.fill"
        case .provisioning, .bootstrapping, .waitingForColabAuth, .waitingForDriveAuth, .preFlight:
            return "cpu"
        case .stopping:
            return "stop.circle"
        case .idle:
            return "sparkles"
        }
    }

    private var compactLabel: String? {
        switch orchestrator.state {
        case .ready:
            if let telemetry = orchestrator.telemetry, telemetry.vramTotalBytes > 0 {
                return LiquidGlassFormatters.formatPercent(telemetry.vramUsageRatio)
            }
            return "GPU"
        case .reconnecting(let attempt, let maxAttempts):
            return "\(attempt)/\(maxAttempts)"
        case .bootstrapping(_, let progress):
            return "\(Int((progress * 100).rounded()))%"
        default:
            return nil
        }
    }
}
