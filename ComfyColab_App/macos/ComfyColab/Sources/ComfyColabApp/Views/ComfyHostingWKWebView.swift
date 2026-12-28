import AppKit
import ComfyColabCore
import SwiftUI
@preconcurrency import WebKit

final class ComfyHostingWKWebView: WKWebView {
    override var acceptsFirstResponder: Bool { !isHidden }
}

struct ComfyWKWebViewRepresentable: NSViewRepresentable {
    let rootURL: URL
    let allowedHost: String?
    let language: AppLanguage
    let isWorkspaceActive: Bool
    let viewModel: ComfyWebViewModel

    init(
        rootURL: URL,
        allowedHost: String? = nil,
        language: AppLanguage,
        isWorkspaceActive: Bool,
        viewModel: ComfyWebViewModel
    ) {
        self.rootURL = rootURL
        self.allowedHost = allowedHost
        self.language = language
        self.isWorkspaceActive = isWorkspaceActive
        self.viewModel = viewModel
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(viewModel: viewModel, language: language, allowedHost: allowedHost)
    }

    func makeNSView(context: Context) -> WKWebView {
        let configuration = WKWebViewConfiguration()
        configuration.websiteDataStore = .default()
        configuration.preferences.isElementFullscreenEnabled = true
        configuration.preferences.javaScriptCanOpenWindowsAutomatically = true
        configuration.defaultWebpagePreferences.allowsContentJavaScript = true

        let webView = ComfyHostingWKWebView(frame: .zero, configuration: configuration)
        webView.appearance = NSAppearance(named: .darkAqua)
        webView.underPageBackgroundColor = NSColor.black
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
        context.coordinator.allowedHost = allowedHost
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
        var allowedHost: String?
        private var loadedRootURL: URL?
        private var observations: [NSKeyValueObservation] = []
        private var activeDownloads: [ObjectIdentifier: URL] = [:]

        init(viewModel: ComfyWebViewModel, language: AppLanguage, allowedHost: String?) {
            self.viewModel = viewModel
            self.language = language
            self.allowedHost = allowedHost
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
                        if let current = view.url, self.isAllowedWorkspaceURL(current) {
                            self.viewModel.currentURL = current
                        }
                    }
                }
            ]
        }

        private func isAllowedWorkspaceURL(_ url: URL) -> Bool {
            WebViewNavigationHelper.isLoopbackHost(url.host)
                || (allowedHost.map { url.host?.caseInsensitiveCompare($0) == .orderedSame } ?? false)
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
                isLinkActivated: isLinkActivated,
                allowedHost: allowedHost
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
            if let current = webView.url, isAllowedWorkspaceURL(current) {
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
                isLinkActivated: true,
                allowedHost: allowedHost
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
