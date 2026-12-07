import AppKit
import ComfyColabCore
import SwiftUI
@preconcurrency import WebKit

/// Observable state and actions bridging the native Liquid Glass toolbar and `WKWebView`.
@MainActor
final class ComfyWebViewModel: ObservableObject {
    enum DownloadBannerState: Equatable {
        case downloading(filename: String?)
        case saved(fileURL: URL)
        case failed(message: String)
    }

    @Published var canGoBack: Bool = false
    @Published var canGoForward: Bool = false
    @Published var isLoading: Bool = false
    @Published var estimatedProgress: Double = 0
    @Published var pageZoom: CGFloat = 1.0
    @Published var currentURL: URL?
    @Published var downloadBanner: DownloadBannerState?

    fileprivate weak var webView: WKWebView?
    private var dismissTask: Task<Void, Never>?

    var zoomPercentageText: String {
        let zoom = max(0.25, pageZoom)
        return "\(Int((zoom * 100).rounded()))%"
    }

    func goBack() {
        webView?.goBack()
    }

    func goForward() {
        webView?.goForward()
    }

    func reload() {
        guard let webView else { return }
        if webView.url != nil {
            webView.reload()
        } else if let fallbackURL = currentURL {
            webView.load(URLRequest(url: fallbackURL))
        }
    }

    func resetZoom() {
        guard let webView else { return }
        webView.pageZoom = 1.0
        webView.setMagnification(1.0, centeredAt: .zero)
        pageZoom = 1.0
    }

    func markDownloadStarted(filename: String?) {
        dismissTask?.cancel()
        downloadBanner = .downloading(filename: filename)
    }

    func markDownloadSaved(fileURL: URL) {
        dismissTask?.cancel()
        downloadBanner = .saved(fileURL: fileURL)
        scheduleAutoDismiss(afterSeconds: 7)
    }

    func markDownloadFailed(message: String) {
        dismissTask?.cancel()
        downloadBanner = .failed(message: message)
        scheduleAutoDismiss(afterSeconds: 7)
    }

    func dismissDownloadBanner() {
        dismissTask?.cancel()
        downloadBanner = nil
    }

    func revealDownloadedFile(_ fileURL: URL) {
        NSWorkspace.shared.activateFileViewerSelecting([fileURL])
    }

    private func scheduleAutoDismiss(afterSeconds seconds: UInt64) {
        dismissTask = Task { @MainActor [weak self] in
            try? await Task.sleep(nanoseconds: seconds * 1_000_000_000)
            guard !Task.isCancelled else { return }
            self?.downloadBanner = nil
        }
    }
}

/// Embedded ComfyUI desktop workspace with Dark Liquid Glass toolbar, file dialogs, JS prompts, and downloads.
struct ComfyWebView: View {
    let url: URL
    let language: AppLanguage
    let accentColor: Color
    let isWorkspaceActive: Bool
    let reconnectAttempt: (attempt: Int, maxAttempts: Int)?
    let onOpenExternalBrowser: () -> Void

    @StateObject private var viewModel = ComfyWebViewModel()

    var body: some View {
        VStack(spacing: 10) {
            glassToolbar
            webSurface
        }
        .padding(14)
    }

    // MARK: - Dark Liquid Glass Toolbar

    private var glassToolbar: some View {
        HStack(spacing: 10) {
            LiquidGlassContainer(spacing: 6) {
                HStack(spacing: 6) {
                    toolbarIconButton(
                        systemImage: "chevron.backward",
                        help: AppStrings.text(.webViewBack, language: language),
                        disabled: !viewModel.canGoBack
                    ) {
                        viewModel.goBack()
                    }

                    toolbarIconButton(
                        systemImage: "chevron.forward",
                        help: AppStrings.text(.webViewForward, language: language),
                        disabled: !viewModel.canGoForward
                    ) {
                        viewModel.goForward()
                    }

                    toolbarIconButton(
                        systemImage: "arrow.clockwise",
                        help: AppStrings.text(.webViewReload, language: language),
                        disabled: false
                    ) {
                        viewModel.reload()
                    }

                    resetZoomButton
                }
            }

            endpointPill

            Spacer(minLength: 8)

            Button(action: onOpenExternalBrowser) {
                Label(
                    AppStrings.text(.openExternalBrowserButton, language: language),
                    systemImage: "safari"
                )
            }
            .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.cyanAccent)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .liquidGlassCard(cornerRadius: 16, tint: accentColor)
    }

    private func toolbarIconButton(
        systemImage: String,
        help: String,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 12, weight: .semibold))
                .frame(width: 16, height: 14)
        }
        .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.slateAccent)
        .disabled(disabled)
        .help(help)
        .accessibilityLabel(help)
    }

    @ViewBuilder
    private var resetZoomButton: some View {
        let baseButton = Button {
            viewModel.resetZoom()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11, weight: .semibold))
                Text(viewModel.zoomPercentageText)
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
            }
        }
        .liquidGlassButton(
            prominent: abs(viewModel.pageZoom - 1.0) > 0.01,
            tint: LiquidGlassPalette.indigoAccent
        )
        .help(AppStrings.text(.webViewResetZoom, language: language))
        .accessibilityLabel(AppStrings.text(.webViewResetZoom, language: language))

        if isWorkspaceActive {
            baseButton.keyboardShortcut("0", modifiers: .command)
        } else {
            baseButton
        }
    }

    private var endpointPill: some View {
        let displayURL = viewModel.currentURL ?? url
        return HStack(spacing: 7) {
            if viewModel.isLoading {
                ProgressView()
                    .controlSize(.mini)
            } else {
                Circle()
                    .fill(reconnectAttempt == nil ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.orangeAccent)
                    .frame(width: 7, height: 7)
            }

            Text(displayURL.absoluteString)
                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                .foregroundStyle(LiquidGlassPalette.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .padding(.horizontal, 10)
        .padding(.vertical, 5)
        .liquidGlassPill(
            tint: reconnectAttempt == nil ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.orangeAccent
        )
    }

    // MARK: - Web Surface & Floating Status Pills

    private var webSurface: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)

        return ZStack(alignment: .top) {
            ComfyWKWebViewRepresentable(
                rootURL: url,
                language: language,
                isWorkspaceActive: isWorkspaceActive,
                viewModel: viewModel
            )
            .clipShape(shape)

            if viewModel.isLoading {
                ProgressView(value: max(0.05, min(1.0, viewModel.estimatedProgress)))
                    .tint(LiquidGlassPalette.emeraldAccent)
                    .progressViewStyle(.linear)
                    .padding(.horizontal, 2)
            }

            if let reconnectAttempt {
                HStack(spacing: 8) {
                    ProgressView()
                        .controlSize(.mini)
                    Text(
                        "\(AppStrings.text(.reconnectBannerText, language: language)) (\(reconnectAttempt.attempt)/\(reconnectAttempt.maxAttempts))"
                    )
                    .font(.system(size: 11.5, weight: .semibold).monospacedDigit())
                    .foregroundStyle(LiquidGlassPalette.orangeAccent)
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 7)
                .liquidGlassPill(tint: LiquidGlassPalette.orangeAccent)
                .padding(.top, 12)
            }
        }
        .overlay(alignment: .bottomTrailing) {
            if let banner = viewModel.downloadBanner {
                downloadBannerPill(banner)
                    .padding(14)
            }
        }
        .background(LiquidGlassPalette.obsidianTop)
    }

    @ViewBuilder
    private func downloadBannerPill(_ banner: ComfyWebViewModel.DownloadBannerState) -> some View {
        switch banner {
        case .downloading(let filename):
            HStack(spacing: 8) {
                ProgressView()
                    .controlSize(.mini)
                Text(
                    filename.map { "\(AppStrings.text(.webViewDownloading, language: language)): \($0)" }
                        ?? AppStrings.text(.webViewDownloading, language: language)
                )
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(LiquidGlassPalette.textPrimary)
                .lineLimit(1)
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .liquidGlassPill(tint: LiquidGlassPalette.cyanAccent)

        case .saved(let fileURL):
            HStack(spacing: 10) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.emeraldAccent)

                VStack(alignment: .leading, spacing: 1) {
                    Text("\(AppStrings.text(.webViewDownloadSavedTitle, language: language)): \(fileURL.lastPathComponent)")
                        .font(.system(size: 12, weight: .semibold))
                        .foregroundStyle(LiquidGlassPalette.textPrimary)
                        .lineLimit(1)
                    Text(AppStrings.text(.webViewDownloadSavedBody, language: language))
                        .font(.system(size: 10.5))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                        .lineLimit(1)
                }

                Button {
                    viewModel.revealDownloadedFile(fileURL)
                } label: {
                    Label(
                        AppStrings.text(.webViewRevealInFinder, language: language),
                        systemImage: "folder"
                    )
                    .font(.system(size: 11, weight: .semibold))
                }
                .liquidGlassButton(prominent: false, tint: LiquidGlassPalette.emeraldAccent)

                Button {
                    viewModel.dismissDownloadBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(AppStrings.text(.downloaderCloseButton, language: language))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .liquidGlassChrome(cornerRadius: 14, tint: LiquidGlassPalette.emeraldAccent)

        case .failed(let message):
            HStack(spacing: 8) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.redAccent)

                Text("\(AppStrings.text(.webViewDownloadFailed, language: language)): \(message)")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                    .lineLimit(2)

                Button {
                    viewModel.dismissDownloadBanner()
                } label: {
                    Image(systemName: "xmark")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundStyle(LiquidGlassPalette.textSecondary)
                }
                .buttonStyle(.plain)
                .accessibilityLabel(AppStrings.text(.downloaderCloseButton, language: language))
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .liquidGlassChrome(cornerRadius: 14, tint: LiquidGlassPalette.redAccent)
        }
    }
}

// MARK: - WKWebView AppKit Host & Delegates

private final class ComfyHostingWKWebView: WKWebView {
    override var acceptsFirstResponder: Bool { !isHidden }
}

private struct ComfyWKWebViewRepresentable: NSViewRepresentable {
    let rootURL: URL
    let language: AppLanguage
    let isWorkspaceActive: Bool
    let viewModel: ComfyWebViewModel

    func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: viewModel, language: language)
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = ComfyHostingWKWebView(frame: .zero, configuration: configuration)
        webView.appearance = NSAppearance(named: .darkAqua)
        webView.underPageBackgroundColor = NSColor(red: 0.035, green: 0.043, blue: 0.063, alpha: 1.0)
        webView.allowsBackForwardNavigationGestures = true
        webView.allowsMagnification = true
        webView.isHidden = !isWorkspaceActive
        webView.navigationDelegate = context.coordinator
        webView.uiDelegate = context.coordinator

        context.coordinator.attach(webView: webView)
        context.coordinator.loadIfNeeded(rootURL, in: webView)
        return webView
    }

    func updateNSView(_ webView: WKWebView, context: Context) {
        context.coordinator.language = language
        webView.isHidden = !isWorkspaceActive
        if !isWorkspaceActive,
           let window = webView.window,
           let responderView = window.firstResponder as? NSView,
           responderView === webView || responderView.isDescendant(of: webView) {
            window.makeFirstResponder(nil)
        }
        context.coordinator.loadIfNeeded(rootURL, in: webView)
    }

    static func dismantleNSView(_ webView: WKWebView, coordinator: Coordinator) {
        coordinator.detach(webView: webView)
    }

    @MainActor
    final class Coordinator: NSObject, WKNavigationDelegate, WKDownloadDelegate, WKUIDelegate {
        private let viewModel: ComfyWebViewModel
        var language: AppLanguage
        private var loadedRootURL: URL?
        private var observations: [NSKeyValueObservation] = []
        private var activeDownloads: [ObjectIdentifier: URL] = [:]

        init(viewModel: ComfyWebViewModel, language: AppLanguage) {
            self.viewModel = viewModel
            self.language = language
        }

        func attach(webView: WKWebView) {
            viewModel.webView = webView
            observations = [
                webView.observe(\.canGoBack, options: [.initial, .new]) { [weak self] view, _ in
                    Task { @MainActor [weak self, weak view] in
                        guard let self, let view else { return }
                        self.viewModel.canGoBack = view.canGoBack
                    }
                },
                webView.observe(\.canGoForward, options: [.initial, .new]) { [weak self] view, _ in
                    Task { @MainActor [weak self, weak view] in
                        guard let self, let view else { return }
                        self.viewModel.canGoForward = view.canGoForward
                    }
                },
                webView.observe(\.isLoading, options: [.initial, .new]) { [weak self] view, _ in
                    Task { @MainActor [weak self, weak view] in
                        guard let self, let view else { return }
                        self.viewModel.isLoading = view.isLoading
                    }
                },
                webView.observe(\.estimatedProgress, options: [.initial, .new]) { [weak self] view, _ in
                    Task { @MainActor [weak self, weak view] in
                        guard let self, let view else { return }
                        self.viewModel.estimatedProgress = view.estimatedProgress
                    }
                },
                webView.observe(\.pageZoom, options: [.initial, .new]) { [weak self] view, _ in
                    Task { @MainActor [weak self, weak view] in
                        guard let self, let view else { return }
                        self.viewModel.pageZoom = view.pageZoom
                    }
                },
                webView.observe(\.url, options: [.initial, .new]) { [weak self] view, _ in
                    Task { @MainActor [weak self, weak view] in
                        guard let self, let view else { return }
                        if let current = view.url, WebViewNavigationHelper.isLoopbackHost(current.host) {
                            self.viewModel.currentURL = current
                        }
                    }
                }
            ]
        }

        func detach(webView: WKWebView) {
            observations.forEach { $0.invalidate() }
            observations.removeAll()
            webView.navigationDelegate = nil
            webView.uiDelegate = nil
            if viewModel.webView === webView {
                viewModel.webView = nil
            }
        }

        func loadIfNeeded(_ rootURL: URL, in webView: WKWebView) {
            guard loadedRootURL != rootURL else { return }
            loadedRootURL = rootURL
            viewModel.currentURL = rootURL
            webView.load(URLRequest(url: rootURL))
        }

        // MARK: - WKNavigationDelegate

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationAction: WKNavigationAction,
            decisionHandler: @escaping @MainActor @Sendable (WKNavigationActionPolicy) -> Void
        ) {
            let isMainFrame = navigationAction.targetFrame?.isMainFrame ?? true
            let isLinkActivated = navigationAction.navigationType == .linkActivated
            let decision = WebViewNavigationHelper.navigationDecision(
                for: navigationAction.request.url,
                shouldPerformDownload: navigationAction.shouldPerformDownload,
                isMainFrame: isMainFrame,
                isLinkActivated: isLinkActivated
            )

            switch decision {
            case .allow:
                decisionHandler(.allow)
            case .download:
                decisionHandler(.download)
            case .openExternally:
                if let externalURL = navigationAction.request.url {
                    NSWorkspace.shared.open(externalURL)
                }
                decisionHandler(.cancel)
            case .cancel:
                decisionHandler(.cancel)
            }
        }

        func webView(
            _ webView: WKWebView,
            decidePolicyFor navigationResponse: WKNavigationResponse,
            decisionHandler: @escaping @MainActor @Sendable (WKNavigationResponsePolicy) -> Void
        ) {
            let httpResponse = navigationResponse.response as? HTTPURLResponse
            let contentDisposition = httpResponse?.value(forHTTPHeaderField: "Content-Disposition")
            let shouldDownload = WebViewNavigationHelper.shouldDownloadResponse(
                canShowMIMEType: navigationResponse.canShowMIMEType,
                contentDisposition: contentDisposition,
                isForMainFrame: navigationResponse.isForMainFrame
            )
            decisionHandler(shouldDownload ? .download : .allow)
        }

        func webView(_ webView: WKWebView, navigationAction: WKNavigationAction, didBecome download: WKDownload) {
            download.delegate = self
            viewModel.markDownloadStarted(filename: nil)
        }

        func webView(_ webView: WKWebView, navigationResponse: WKNavigationResponse, didBecome download: WKDownload) {
            download.delegate = self
            let httpResponse = navigationResponse.response as? HTTPURLResponse
            let contentDisposition = httpResponse?.value(forHTTPHeaderField: "Content-Disposition")
            let previewName = WebViewNavigationHelper.preferredDownloadFilename(
                suggestedFilename: navigationResponse.response.suggestedFilename,
                mimeType: navigationResponse.response.mimeType,
                contentDisposition: contentDisposition
            )
            viewModel.markDownloadStarted(filename: previewName)
        }

        func webView(_ webView: WKWebView, didFinish navigation: WKNavigation!) {
            viewModel.pageZoom = webView.pageZoom
            if let current = webView.url, WebViewNavigationHelper.isLoopbackHost(current.host) {
                viewModel.currentURL = current
            }
        }

        func webView(_ webView: WKWebView, didFail navigation: WKNavigation!, withError error: Error) {
            handleNavigationFailure(error)
        }

        func webView(_ webView: WKWebView, didFailProvisionalNavigation navigation: WKNavigation!, withError error: Error) {
            handleNavigationFailure(error)
        }

        func webViewWebContentProcessDidTerminate(_ webView: WKWebView) {
            webView.reload()
        }

        private func handleNavigationFailure(_ error: Error) {
            let nsError = error as NSError
            if nsError.domain == NSURLErrorDomain && nsError.code == NSURLErrorCancelled {
                return
            }
            // WebKit emits WebKitErrorFrameLoadInterruptedByPolicyChange (102) when handing off to WKDownload or external browser.
            if nsError.domain == "WebKitErrorDomain" && nsError.code == 102 {
                return
            }
            viewModel.isLoading = false
        }

        // MARK: - WKDownloadDelegate

        func download(
            _ download: WKDownload,
            decideDestinationUsing response: URLResponse,
            suggestedFilename: String,
            completionHandler: @escaping @MainActor @Sendable (URL?) -> Void
        ) {
            let downloadsDirectory = WebViewNavigationHelper.defaultDownloadsDirectory()
            try? FileManager.default.createDirectory(at: downloadsDirectory, withIntermediateDirectories: true)

            let httpResponse = response as? HTTPURLResponse
            let contentDisposition = httpResponse?.value(forHTTPHeaderField: "Content-Disposition")
            let preferredName = WebViewNavigationHelper.preferredDownloadFilename(
                suggestedFilename: suggestedFilename,
                mimeType: response.mimeType,
                contentDisposition: contentDisposition
            )
            let reservedNames = Set(activeDownloads.values.map { $0.lastPathComponent.lowercased() })
            var destinationURL = WebViewNavigationHelper.uniqueDestinationURL(
                in: downloadsDirectory,
                suggestedFilename: preferredName
            )
            if reservedNames.contains(destinationURL.lastPathComponent.lowercased()) {
                let baseName = destinationURL.deletingPathExtension().lastPathComponent
                let ext = destinationURL.pathExtension
                var suffix = 2
                while FileManager.default.fileExists(atPath: destinationURL.path) ||
                    reservedNames.contains(destinationURL.lastPathComponent.lowercased()) {
                    let nextName = ext.isEmpty ? "\(baseName) (\(suffix))" : "\(baseName) (\(suffix)).\(ext)"
                    destinationURL = downloadsDirectory.appendingPathComponent(nextName, isDirectory: false)
                    suffix += 1
                }
            }

            activeDownloads[ObjectIdentifier(download)] = destinationURL
            viewModel.markDownloadStarted(filename: destinationURL.lastPathComponent)
            completionHandler(destinationURL)
        }

        func downloadDidFinish(_ download: WKDownload) {
            if let savedURL = activeDownloads.removeValue(forKey: ObjectIdentifier(download)) {
                viewModel.markDownloadSaved(fileURL: savedURL)
            }
        }

        func download(_ download: WKDownload, didFailWithError error: Error, resumeData: Data?) {
            activeDownloads.removeValue(forKey: ObjectIdentifier(download))
            viewModel.markDownloadFailed(message: error.localizedDescription)
        }

        // MARK: - WKUIDelegate

        func webView(
            _ webView: WKWebView,
            createWebViewWith configuration: WKWebViewConfiguration,
            for navigationAction: WKNavigationAction,
            windowFeatures: WKWindowFeatures
        ) -> WKWebView? {
            let decision = WebViewNavigationHelper.navigationDecision(
                for: navigationAction.request.url,
                shouldPerformDownload: navigationAction.shouldPerformDownload,
                isMainFrame: true,
                isLinkActivated: true
            )

            switch decision {
            case .openExternally:
                if let url = navigationAction.request.url {
                    NSWorkspace.shared.open(url)
                }
            case .download:
                webView.startDownload(using: navigationAction.request) { [weak self] download in
                    guard let self else { return }
                    download.delegate = self
                    self.viewModel.markDownloadStarted(filename: nil)
                }
            case .allow:
                webView.load(navigationAction.request)
            case .cancel:
                break
            }
            return nil
        }

        func webView(
            _ webView: WKWebView,
            runOpenPanelWith parameters: WKOpenPanelParameters,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor @Sendable ([URL]?) -> Void
        ) {
            let panel = NSOpenPanel()
            panel.appearance = NSAppearance(named: .darkAqua)
            panel.canChooseFiles = true
            panel.canChooseDirectories = parameters.allowsDirectories
            panel.allowsMultipleSelection = parameters.allowsMultipleSelection
            panel.resolvesAliases = true

            if let window = webView.window {
                panel.beginSheetModal(for: window) { response in
                    completionHandler(response == .OK ? panel.urls : nil)
                }
            } else {
                panel.begin { response in
                    completionHandler(response == .OK ? panel.urls : nil)
                }
            }
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptAlertPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor @Sendable () -> Void
        ) {
            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = AppStrings.text(.webViewJSAlertTitle, language: language)
            alert.informativeText = message
            alert.addButton(withTitle: AppStrings.text(.webViewOK, language: language))
            alert.window.appearance = NSAppearance(named: .darkAqua)

            if let window = webView.window {
                alert.beginSheetModal(for: window) { _ in
                    completionHandler()
                }
            } else {
                alert.runModal()
                completionHandler()
            }
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptConfirmPanelWithMessage message: String,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor @Sendable (Bool) -> Void
        ) {
            let alert = NSAlert()
            alert.alertStyle = .warning
            alert.messageText = AppStrings.text(.webViewJSConfirmTitle, language: language)
            alert.informativeText = message
            alert.addButton(withTitle: AppStrings.text(.webViewOK, language: language))
            alert.addButton(withTitle: AppStrings.text(.cancelButton, language: language))
            alert.window.appearance = NSAppearance(named: .darkAqua)

            if let window = webView.window {
                alert.beginSheetModal(for: window) { response in
                    completionHandler(response == .alertFirstButtonReturn)
                }
            } else {
                let response = alert.runModal()
                completionHandler(response == .alertFirstButtonReturn)
            }
        }

        func webView(
            _ webView: WKWebView,
            runJavaScriptTextInputPanelWithPrompt prompt: String,
            defaultText: String?,
            initiatedByFrame frame: WKFrameInfo,
            completionHandler: @escaping @MainActor @Sendable (String?) -> Void
        ) {
            let alert = NSAlert()
            alert.alertStyle = .informational
            alert.messageText = AppStrings.text(.webViewJSPromptTitle, language: language)
            alert.informativeText = prompt
            alert.addButton(withTitle: AppStrings.text(.webViewOK, language: language))
            alert.addButton(withTitle: AppStrings.text(.cancelButton, language: language))

            let inputField = NSTextField(frame: NSRect(x: 0, y: 0, width: 320, height: 24))
            inputField.stringValue = defaultText ?? ""
            inputField.usesSingleLineMode = true
            inputField.cell?.lineBreakMode = .byTruncatingTail
            inputField.appearance = NSAppearance(named: .darkAqua)
            alert.accessoryView = inputField
            alert.window.appearance = NSAppearance(named: .darkAqua)
            alert.window.initialFirstResponder = inputField
            alert.layout()

            if let window = webView.window {
                alert.beginSheetModal(for: window) { response in
                    completionHandler(response == .alertFirstButtonReturn ? inputField.stringValue : nil)
                }
            } else {
                let response = alert.runModal()
                completionHandler(response == .alertFirstButtonReturn ? inputField.stringValue : nil)
            }
        }
    }
}
