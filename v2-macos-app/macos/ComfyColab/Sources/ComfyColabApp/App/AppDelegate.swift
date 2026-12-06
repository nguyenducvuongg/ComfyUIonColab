import AppKit
import ComfyColabCore
import Foundation
@preconcurrency import UserNotifications

/// Safely delivers macOS local notifications when running as a bundled `.app` with a valid bundle ID.
@MainActor
enum AppNotificationDispatcher {
    static func requestAuthorizationIfBundled() {
        guard Bundle.main.bundleIdentifier != nil else { return }
        UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound]) { _, _ in }
    }

    static func postNotification(identifier: String, title: String, body: String) {
        guard Bundle.main.bundleIdentifier != nil else { return }
        let content = UNMutableNotificationContent()
        content.title = title
        content.body = body
        content.sound = .default

        let request = UNNotificationRequest(identifier: identifier, content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request, withCompletionHandler: nil)
    }
}

/// Enforces DarkAqua appearance, intercepts Quit/Sleep while remote GPU is active, and handles window reopen.
@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private weak var orchestrator: ColabOrchestrator?
    private var openDashboardHandler: (@MainActor () -> Void)?
    private var sleepObserver: NSObjectProtocol?
    private var isFinalizingQuitAfterStop = false

    func bind(orchestrator: ColabOrchestrator, openDashboard: @escaping @MainActor () -> Void) {
        self.orchestrator = orchestrator
        self.openDashboardHandler = openDashboard
    }

    func applicationWillFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.appearance = NSAppearance(named: .darkAqua)
        AppNotificationDispatcher.requestAuthorizationIfBundled()

        sleepObserver = NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.willSleepNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleSystemWillSleep()
            }
        }
    }

    func applicationWillTerminate(_ notification: Notification) {
        if let sleepObserver {
            NSWorkspace.shared.notificationCenter.removeObserver(sleepObserver)
            self.sleepObserver = nil
        }
    }

    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows flag: Bool) -> Bool {
        if !flag {
            openDashboardHandler?()
        }
        return true
    }

    func applicationShouldTerminate(_ sender: NSApplication) -> NSApplication.TerminateReply {
        if isFinalizingQuitAfterStop {
            return .terminateNow
        }

        guard let orchestrator, orchestrator.canForceStopRemoteRuntime else {
            return .terminateNow
        }

        let language = orchestrator.settings.language
        NSApp.activate(ignoringOtherApps: true)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = AppStrings.text(.quitConfirmTitle, language: language)
        alert.informativeText = AppStrings.text(.quitConfirmMessage, language: language)
        alert.addButton(withTitle: AppStrings.text(.quitStopAndExitButton, language: language))
        alert.addButton(withTitle: AppStrings.text(.quitKeepRunningAndExitButton, language: language))
        alert.addButton(withTitle: AppStrings.text(.quitCancelButton, language: language))
        alert.window.appearance = NSAppearance(named: .darkAqua)

        let response = alert.runModal()
        switch response {
        case .alertFirstButtonReturn:
            isFinalizingQuitAfterStop = true
            Task { @MainActor [weak self] in
                await orchestrator.stopSession()
                if orchestrator.canForceStopRemoteRuntime {
                    self?.isFinalizingQuitAfterStop = false
                    NSApp.reply(toApplicationShouldTerminate: false)
                    self?.openDashboardHandler?()
                    NSApp.activate(ignoringOtherApps: true)
                } else {
                    NSApp.reply(toApplicationShouldTerminate: true)
                    self?.isFinalizingQuitAfterStop = false
                }
            }
            return .terminateLater

        case .alertSecondButtonReturn:
            return .terminateNow

        default:
            return .terminateCancel
        }
    }

    private func handleSystemWillSleep() {
        guard let orchestrator, orchestrator.canForceStopRemoteRuntime else { return }
        let language = orchestrator.settings.language
        AppNotificationDispatcher.postNotification(
            identifier: "com.comfycolab.sleep-warning",
            title: AppStrings.text(.sleepWarningNotificationTitle, language: language),
            body: AppStrings.text(.sleepWarningNotificationBody, language: language)
        )
    }
}
