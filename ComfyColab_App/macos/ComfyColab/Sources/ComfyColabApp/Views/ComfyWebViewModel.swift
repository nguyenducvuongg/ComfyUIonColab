import AppKit
import ComfyColabCore
import SwiftUI
@preconcurrency import WebKit

/// Observable state and actions bridging the native workspace toolbar and `WKWebView`.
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

    weak var webView: WKWebView?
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

enum WorkspaceViewMode: String, CaseIterable, Identifiable {
    case comfyUI
    case comfyReel
    case split

    var id: String { rawValue }

    func title(language: AppLanguage) -> String {
        switch self {
        case .comfyUI:
            return AppStrings.text(.workspaceModeComfyUI, language: language)
        case .comfyReel:
            return AppStrings.text(.workspaceModeComfyReel, language: language)
        case .split:
            return AppStrings.text(.workspaceModeSplit, language: language)
        }
    }
}
