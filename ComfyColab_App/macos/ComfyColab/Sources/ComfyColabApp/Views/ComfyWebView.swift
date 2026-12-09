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

/// Embedded ComfyUI desktop workspace with persistent Dual-Pane ComfyUI + ComfyReel support, split slider, and pop-out.
struct ComfyWebView: View {
    let url: URL
    let language: AppLanguage
    let accentColor: Color
    let isWorkspaceActive: Bool
    let isComfyReelEnabled: Bool
    let tailscaleURL: URL?
    let preferTailscaleDirect: Bool
    let reconnectAttempt: (attempt: Int, maxAttempts: Int)?
    @Binding var isToolbarCollapsed: Bool
    let onOpenExternalBrowser: () -> Void
    let onPopOutComfyReel: () -> Void
    let onShowPhoneVCamQR: (() -> Void)?

    @StateObject private var comfyViewModel = ComfyWebViewModel()
    @StateObject private var reelViewModel = ComfyWebViewModel()
    @State private var workspaceMode: WorkspaceViewMode = .comfyUI
    @State private var hasActivatedComfyReel: Bool = false
    @State private var useTailscaleRoute: Bool
    @State private var splitRatio: CGFloat = 0.56
    @State private var dragStartRatio: CGFloat?

    init(
        url: URL,
        language: AppLanguage,
        accentColor: Color,
        isWorkspaceActive: Bool,
        isComfyReelEnabled: Bool = false,
        tailscaleURL: URL? = nil,
        preferTailscaleDirect: Bool = true,
        reconnectAttempt: (attempt: Int, maxAttempts: Int)? = nil,
        isToolbarCollapsed: Binding<Bool> = .constant(false),
        onOpenExternalBrowser: @escaping () -> Void,
        onPopOutComfyReel: @escaping () -> Void = {},
        onShowPhoneVCamQR: (() -> Void)? = nil
    ) {
        self.url = url
        self.language = language
        self.accentColor = accentColor
        self.isWorkspaceActive = isWorkspaceActive
        self.isComfyReelEnabled = isComfyReelEnabled
        self.tailscaleURL = tailscaleURL
        self.preferTailscaleDirect = preferTailscaleDirect
        self.reconnectAttempt = reconnectAttempt
        _isToolbarCollapsed = isToolbarCollapsed
        self.onOpenExternalBrowser = onOpenExternalBrowser
        self.onPopOutComfyReel = onPopOutComfyReel
        self.onShowPhoneVCamQR = onShowPhoneVCamQR
        _useTailscaleRoute = State(initialValue: preferTailscaleDirect)
    }

    private var activeViewModel: ComfyWebViewModel {
        workspaceMode == .comfyReel ? reelViewModel : comfyViewModel
    }

    private var comfyPaneActive: Bool {
        isWorkspaceActive && (workspaceMode == .comfyUI || workspaceMode == .split)
    }

    private var reelPaneActive: Bool {
        isWorkspaceActive && hasActivatedComfyReel && (workspaceMode == .comfyReel || workspaceMode == .split)
    }

    private var isTailscaleRouteActive: Bool {
        useTailscaleRoute && tailscaleURL != nil
    }

    private var effectiveRootURL: URL {
        (useTailscaleRoute ? tailscaleURL : nil) ?? url
    }

    private var comfyReelURL: URL {
        WebViewNavigationHelper.comfyReelURL(from: effectiveRootURL)
    }

    var body: some View {
        VStack(spacing: isToolbarCollapsed ? 0 : 8) {
            if !isToolbarCollapsed {
                glassToolbar
                    .transition(.move(edge: .top).combined(with: .opacity))
            }
            webSurface
        }
        .padding(.horizontal, isToolbarCollapsed ? 6 : 10)
        .padding(.bottom, isToolbarCollapsed ? 6 : 10)
        .padding(.top, isToolbarCollapsed ? 4 : 6)
        .onChange(of: workspaceMode) { _, nextMode in
            if nextMode == .comfyReel || nextMode == .split {
                hasActivatedComfyReel = true
            }
        }
        .onChange(of: preferTailscaleDirect) { _, nextValue in
            useTailscaleRoute = nextValue
        }
        .onChange(of: tailscaleURL) { _, nextURL in
            if nextURL != nil && preferTailscaleDirect {
                useTailscaleRoute = true
            }
        }
    }

    // MARK: - Dark Tech Noir Workspace Bar

    private var glassToolbar: some View {
        let vm = activeViewModel
        let barShape = RoundedRectangle(cornerRadius: 10, style: .continuous)
        return ViewThatFits(in: .horizontal) {
            toolbarRow(for: vm, compactActions: false)
            toolbarRow(for: vm, compactActions: true)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .frame(height: 36)
        .background(Color(red: 0.039, green: 0.051, blue: 0.071), in: barShape)
        .overlay(
            barShape.strokeBorder(Color.white.opacity(0.09), lineWidth: 1)
        )
    }

    private func toolbarRow(for vm: ComfyWebViewModel, compactActions: Bool) -> some View {
        HStack(spacing: 7) {
            HStack(spacing: 3) {
                toolbarIconButton(
                    systemImage: "chevron.backward",
                    help: AppStrings.text(.webViewBack, language: language),
                    disabled: !vm.canGoBack
                ) {
                    vm.goBack()
                }

                toolbarIconButton(
                    systemImage: "chevron.forward",
                    help: AppStrings.text(.webViewForward, language: language),
                    disabled: !vm.canGoForward
                ) {
                    vm.goForward()
                }

                toolbarIconButton(
                    systemImage: "arrow.clockwise",
                    help: AppStrings.text(.webViewReload, language: language),
                    disabled: false
                ) {
                    vm.reload()
                }

                resetZoomButton(for: vm)
            }
            .fixedSize(horizontal: true, vertical: false)

            endpointPill(for: vm)
                .frame(minWidth: 72, idealWidth: compactActions ? 130 : 190, maxWidth: .infinity, alignment: .leading)
                .layoutPriority(-1)

            workspaceModeSwitcher
                .fixedSize(horizontal: true, vertical: false)

            if tailscaleURL != nil {
                Button {
                    useTailscaleRoute.toggle()
                } label: {
                    HStack(spacing: 4) {
                        Image(systemName: isTailscaleRouteActive ? "bolt.horizontal.fill" : "terminal")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(isTailscaleRouteActive ? LiquidGlassPalette.cyanAccent : LiquidGlassPalette.textSecondary)
                        Text(AppStrings.text(isTailscaleRouteActive ? .workspaceRouteTailscale : .workspaceRouteSSH, language: language))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                            .lineLimit(1)
                    }
                    .frame(height: 24)
                    .padding(.horizontal, 8)
                    .background(
                        isTailscaleRouteActive
                            ? LiquidGlassPalette.cyanAccent.opacity(0.14)
                            : Color.white.opacity(0.05),
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(
                                isTailscaleRouteActive
                                    ? LiquidGlassPalette.cyanAccent.opacity(0.45)
                                    : Color.white.opacity(0.09),
                                lineWidth: 1
                            )
                    )
                }
                .buttonStyle(.plain)
                .fixedSize(horizontal: true, vertical: false)
                .help(AppStrings.text(.workspaceRouteTooltip, language: language))

                if let onShowPhoneVCamQR {
                    toolbarIconButton(
                        systemImage: "qrcode",
                        help: AppStrings.text(.phoneVCamButton, language: language),
                        disabled: false,
                        action: onShowPhoneVCamQR
                    )
                    .fixedSize(horizontal: true, vertical: false)
                }
            }

            if isComfyReelEnabled {
                if compactActions {
                    toolbarIconButton(
                        systemImage: "arrow.up.forward.square",
                        help: AppStrings.text(.workspacePopOutComfyReel, language: language),
                        disabled: false,
                        action: onPopOutComfyReel
                    )
                    .fixedSize(horizontal: true, vertical: false)
                } else {
                    toolbarLabeledActionButton(
                        title: AppStrings.text(.workspacePopOutComfyReel, language: language),
                        systemImage: "arrow.up.forward.square",
                        help: AppStrings.text(.workspacePopOutComfyReel, language: language),
                        action: onPopOutComfyReel
                    )
                    .fixedSize(horizontal: true, vertical: false)
                }
            }

            if compactActions {
                toolbarIconButton(
                    systemImage: "safari",
                    help: AppStrings.text(.openExternalBrowserButton, language: language),
                    disabled: false,
                    action: onOpenExternalBrowser
                )
                .fixedSize(horizontal: true, vertical: false)
            } else {
                toolbarLabeledActionButton(
                    title: AppStrings.text(.openExternalBrowserButton, language: language),
                    systemImage: "safari",
                    help: AppStrings.text(.openExternalBrowserButton, language: language),
                    action: onOpenExternalBrowser
                )
                .fixedSize(horizontal: true, vertical: false)
            }

            toolbarIconButton(
                systemImage: "chevron.up",
                help: AppStrings.text(.workspaceHideToolbarButton, language: language),
                disabled: false
            ) {
                withAnimation(.easeInOut(duration: 0.16)) {
                    isToolbarCollapsed = true
                }
            }
            .fixedSize(horizontal: true, vertical: false)
        }
    }

    private var workspaceModeSwitcher: some View {
        let trackShape = RoundedRectangle(cornerRadius: 7, style: .continuous)
        return HStack(spacing: 2) {
            ForEach(WorkspaceViewMode.allCases) { mode in
                let isSelected = workspaceMode == mode
                Button {
                    workspaceMode = mode
                } label: {
                    Text(mode.title(language: language))
                        .font(.system(size: 11, weight: isSelected ? .semibold : .medium))
                        .foregroundStyle(isSelected ? LiquidGlassPalette.textPrimary : LiquidGlassPalette.textSecondary)
                        .padding(.horizontal, 9)
                        .frame(height: 20)
                        .background(
                            isSelected ? LiquidGlassPalette.cyanAccent.opacity(0.16) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 5.5, style: .continuous)
                                .strokeBorder(
                                    isSelected ? LiquidGlassPalette.cyanAccent.opacity(0.50) : Color.clear,
                                    lineWidth: 1
                                )
                        )
                }
                .buttonStyle(.plain)
            }
        }
        .padding(2)
        .frame(height: 24)
        .background(Color.white.opacity(0.04), in: trackShape)
        .overlay(trackShape.strokeBorder(Color.white.opacity(0.08), lineWidth: 1))
    }

    private func toolbarIconButton(
        systemImage: String,
        help: String,
        disabled: Bool,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemImage)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(disabled ? LiquidGlassPalette.textTertiary : LiquidGlassPalette.textSecondary)
                .frame(width: 24, height: 24)
                .background(Color.white.opacity(disabled ? 0.02 : 0.05), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
                .overlay(
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .strokeBorder(Color.white.opacity(0.07), lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .help(help)
        .accessibilityLabel(help)
    }

    private func toolbarLabeledActionButton(
        title: String,
        systemImage: String,
        help: String,
        action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            HStack(spacing: 4) {
                Image(systemName: systemImage)
                    .font(.system(size: 10.5, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                    .lineLimit(1)
            }
            .frame(height: 24)
            .padding(.horizontal, 8)
            .background(Color.white.opacity(0.05), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
        .help(help)
    }

    @ViewBuilder
    private func resetZoomButton(for vm: ComfyWebViewModel) -> some View {
        let isZoomed = abs(vm.pageZoom - 1.0) > 0.01
        let baseButton = Button {
            vm.resetZoom()
        } label: {
            HStack(spacing: 4) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(isZoomed ? LiquidGlassPalette.cyanAccent : LiquidGlassPalette.textSecondary)
                Text(vm.zoomPercentageText)
                    .font(.system(size: 11, weight: .semibold).monospacedDigit())
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
            }
            .frame(height: 24)
            .padding(.horizontal, 7)
            .background(
                isZoomed ? LiquidGlassPalette.cyanAccent.opacity(0.14) : Color.white.opacity(0.05),
                in: RoundedRectangle(cornerRadius: 6, style: .continuous)
            )
            .overlay(
                RoundedRectangle(cornerRadius: 6, style: .continuous)
                    .strokeBorder(
                        isZoomed ? LiquidGlassPalette.cyanAccent.opacity(0.45) : Color.white.opacity(0.08),
                        lineWidth: 1
                    )
            )
        }
        .buttonStyle(.plain)
        .help(AppStrings.text(.webViewResetZoom, language: language))
        .accessibilityLabel(AppStrings.text(.webViewResetZoom, language: language))

        if isWorkspaceActive {
            baseButton.keyboardShortcut("0", modifiers: .command)
        } else {
            baseButton
        }
    }

    private func endpointPill(for vm: ComfyWebViewModel) -> some View {
        let fallback = workspaceMode == .comfyReel ? comfyReelURL : effectiveRootURL
        let displayURL = vm.currentURL ?? fallback
        let dotColor: Color = reconnectAttempt != nil
            ? LiquidGlassPalette.orangeAccent
            : (isTailscaleRouteActive ? LiquidGlassPalette.cyanAccent : LiquidGlassPalette.emeraldAccent)

        return HStack(spacing: 6) {
            if vm.isLoading {
                ProgressView()
                    .controlSize(.mini)
            } else {
                Circle()
                    .fill(dotColor)
                    .frame(width: 6, height: 6)
            }

            Text(Self.cleanEndpointLabel(for: displayURL))
                .font(.system(size: 11, weight: .medium, design: .monospaced))
                .foregroundStyle(LiquidGlassPalette.textSecondary)
                .lineLimit(1)
                .truncationMode(.middle)
        }
        .frame(height: 24)
        .padding(.horizontal, 8)
        .background(Color.white.opacity(0.04), in: RoundedRectangle(cornerRadius: 6, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 6, style: .continuous)
                .strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        )
        .help(displayURL.absoluteString)
    }

    private static func cleanEndpointLabel(for url: URL) -> String {
        guard var components = URLComponents(url: url, resolvingAgainstBaseURL: false) else {
            return url.absoluteString
        }
        components.fragment = nil
        components.query = nil
        let host = components.host ?? url.host ?? ""
        let port = components.port.map { ":\($0)" } ?? ""
        let path = components.path
        let suffix = (path.isEmpty || path == "/") ? "" : path
        let combined = "\(host)\(port)\(suffix)"
        return combined.isEmpty ? url.absoluteString : combined
    }

    // MARK: - Web Surface & Floating Status Pills

    private var webSurface: some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        let activeVM = activeViewModel

        return ZStack(alignment: .top) {
            GeometryReader { proxy in
                let totalWidth = max(1, proxy.size.width)
                let dividerWidth: CGFloat = workspaceMode == .split ? 8 : 0
                let available = max(1, totalWidth - dividerWidth)
                let minPane: CGFloat = min(220, available * 0.28)
                let clampedRatio = min(max(splitRatio, 0.25), 0.75)
                let comfySplitWidth = min(max(available * clampedRatio, minPane), max(minPane, available - minPane))
                let comfyWidth = workspaceMode == .split ? comfySplitWidth : totalWidth
                let reelWidth = workspaceMode == .split ? max(minPane, available - comfySplitWidth) : totalWidth

                ZStack(alignment: .leading) {
                    ComfyWKWebViewRepresentable(
                        rootURL: effectiveRootURL,
                        allowedHost: tailscaleURL?.host,
                        language: language,
                        isWorkspaceActive: comfyPaneActive,
                        viewModel: comfyViewModel
                    )
                    .frame(width: comfyWidth, height: proxy.size.height)
                    .offset(x: 0)
                    .opacity(workspaceMode == .comfyReel ? 0 : 1)
                    .allowsHitTesting(workspaceMode != .comfyReel)

                    if hasActivatedComfyReel {
                        ComfyWKWebViewRepresentable(
                            rootURL: comfyReelURL,
                            allowedHost: tailscaleURL?.host,
                            language: language,
                            isWorkspaceActive: reelPaneActive,
                            viewModel: reelViewModel
                        )
                        .frame(width: reelWidth, height: proxy.size.height)
                        .offset(x: workspaceMode == .split ? (comfyWidth + dividerWidth) : 0)
                        .opacity(workspaceMode == .comfyUI ? 0 : 1)
                        .allowsHitTesting(workspaceMode != .comfyUI)
                    }

                    if workspaceMode == .split {
                        splitDividerHandle(availableWidth: available)
                            .frame(width: dividerWidth, height: proxy.size.height)
                            .offset(x: comfyWidth)
                    }
                }
            }
            .clipShape(shape)

            if activeVM.isLoading {
                FLXProgressView(
                    value: max(0.05, min(1.0, activeVM.estimatedProgress)),
                    variant: .primary
                )
                .padding(.horizontal, 2)
            }

            VStack(spacing: 6) {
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
                }

                if !isComfyReelEnabled && (workspaceMode == .comfyReel || workspaceMode == .split) {
                    HStack(spacing: 7) {
                        Image(systemName: "info.circle.fill")
                            .font(.system(size: 12, weight: .semibold))
                            .foregroundStyle(LiquidGlassPalette.cyanAccent)
                        Text(AppStrings.text(.workspaceComfyReelDisabledHint, language: language))
                            .font(.system(size: 11.5, weight: .medium))
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                            .lineLimit(2)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 7)
                    .liquidGlassPill(tint: LiquidGlassPalette.cyanAccent)
                }
            }
            .padding(.top, 12)
        }
        .overlay(alignment: .bottomTrailing) {
            if let banner = activeVM.downloadBanner {
                downloadBannerPill(banner, viewModel: activeVM)
                    .padding(14)
            }
        }
        .background(LiquidGlassPalette.obsidianTop, in: shape)
    }

    private func splitDividerHandle(availableWidth: CGFloat) -> some View {
        Rectangle()
            .fill(Color.white.opacity(0.06))
            .overlay {
                Capsule()
                    .fill(LiquidGlassPalette.cyanAccent.opacity(0.70))
                    .frame(width: 2.5, height: 34)
            }
            .contentShape(Rectangle())
            .onHover { hovering in
                if hovering {
                    NSCursor.resizeLeftRight.push()
                } else {
                    NSCursor.pop()
                }
            }
            .gesture(
                DragGesture(minimumDistance: 2)
                    .onChanged { value in
                        let base = dragStartRatio ?? splitRatio
                        if dragStartRatio == nil {
                            dragStartRatio = base
                        }
                        let nextRatio = base + (value.translation.width / max(1, availableWidth))
                        splitRatio = min(max(nextRatio, 0.25), 0.75)
                    }
                    .onEnded { _ in
                        dragStartRatio = nil
                    }
            )
    }

    @ViewBuilder
    private func downloadBannerPill(_ banner: ComfyWebViewModel.DownloadBannerState, viewModel: ComfyWebViewModel) -> some View {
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

                FLXButton(
                    AppStrings.text(.webViewRevealInFinder, language: language),
                    systemImage: "folder",
                    variant: .secondary
                ) {
                    viewModel.revealDownloadedFile(fileURL)
                }
                .controlSize(.small)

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

/// Standalone pop-out window rendering ComfyReel (`/comfyreel/`) over Tailscale Direct or active SSH tunnel.
struct ComfyReelPopoutView: View {
    @ObservedObject var orchestrator: ColabOrchestrator
    @StateObject private var viewModel = ComfyWebViewModel()
    @State private var isShowingPhoneVCamQR: Bool = false

    private var language: AppLanguage {
        orchestrator.settings.language
    }

    var body: some View {
        ZStack {
            LiquidGlassCanvasBackdrop(accentColor: LiquidGlassPalette.cyanAccent)

            if let baseURL = orchestrator.preferredWorkspaceURL ?? orchestrator.activeLocalURL {
                let reelURL = WebViewNavigationHelper.comfyReelURL(from: baseURL)
                VStack(spacing: 10) {
                    HStack(spacing: 10) {
                        FLXButton(variant: .secondary) {
                            viewModel.reload()
                        } label: {
                            Image(systemName: "arrow.clockwise")
                                .font(.system(size: 12, weight: .semibold))
                        }
                        .controlSize(.small)
                        .help(AppStrings.text(.webViewReload, language: language))

                        HStack(spacing: 7) {
                            Circle()
                                .fill(LiquidGlassPalette.cyanAccent)
                                .frame(width: 7, height: 7)
                            Text((viewModel.currentURL ?? reelURL).absoluteString)
                                .font(.system(size: 11.5, weight: .medium, design: .monospaced))
                                .foregroundStyle(LiquidGlassPalette.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                        }
                        .padding(.horizontal, 10)
                        .padding(.vertical, 5)
                        .liquidGlassPill(tint: LiquidGlassPalette.cyanAccent)

                        Spacer()

                        if orchestrator.tailscaleURL != nil {
                            FLXButton(
                                AppStrings.text(.phoneVCamButton, language: language),
                                systemImage: "qrcode",
                                variant: .secondary
                            ) {
                                isShowingPhoneVCamQR = true
                            }
                            .controlSize(.small)
                            .lineLimit(1)
                            .fixedSize(horizontal: true, vertical: false)
                        }

                        FLXButton(
                            AppStrings.text(.openExternalBrowserButton, language: language),
                            systemImage: "safari",
                            variant: .outline
                        ) {
                            NSWorkspace.shared.open(reelURL)
                        }
                        .controlSize(.small)
                        .lineLimit(1)
                        .fixedSize(horizontal: true, vertical: false)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 9)
                    .liquidGlassChrome(cornerRadius: 16, tint: LiquidGlassPalette.cyanAccent)

                    ZStack(alignment: .top) {
                        ComfyWKWebViewRepresentable(
                            rootURL: reelURL,
                            allowedHost: orchestrator.tailscaleURL?.host,
                            language: language,
                            isWorkspaceActive: true,
                            viewModel: viewModel
                        )
                        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))

                        if viewModel.isLoading {
                            FLXProgressView(
                                value: max(0.05, min(1.0, viewModel.estimatedProgress)),
                                variant: .primary
                            )
                            .padding(.horizontal, 2)
                        }

                        if !orchestrator.settings.installComfyReel {
                            HStack(spacing: 7) {
                                Image(systemName: "info.circle.fill")
                                    .font(.system(size: 12, weight: .semibold))
                                    .foregroundStyle(LiquidGlassPalette.cyanAccent)
                                Text(AppStrings.text(.workspaceComfyReelDisabledHint, language: language))
                                    .font(.system(size: 11.5, weight: .medium))
                                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                                    .lineLimit(2)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 7)
                            .liquidGlassPill(tint: LiquidGlassPalette.cyanAccent)
                            .padding(.top, 12)
                        }
                    }
                }
                .padding(14)
            } else {
                FLXCard {
                    FLXEmpty {
                        FLXEmptyHeader {
                            FLXEmptyMedia(variant: .icon) {
                                Image(systemName: "film.stack")
                                    .font(.system(size: 28))
                                    .foregroundStyle(LiquidGlassPalette.cyanAccent)
                            }
                            FLXEmptyTitle(AppStrings.text(.comfyReelPopoutEmptyTitle, language: language))
                            FLXEmptyDescription(AppStrings.text(.comfyReelPopoutEmptyBody, language: language))
                        }
                    }
                }
                .flxCardStyle(FLXComfyCardStyle(tint: LiquidGlassPalette.cyanAccent, padding: 24))
                .frame(maxWidth: 460)
                .padding(32)
            }
        }
        .sheet(isPresented: $isShowingPhoneVCamQR) {
            if let tsURL = orchestrator.tailscaleURL {
                PhoneVCamQRSheet(
                    tailscaleURL: tsURL,
                    language: language,
                    isComfyReelEnabled: orchestrator.settings.installComfyReel
                )
            }
        }
    }
}

#Preview("ComfyWebView") {
    ComfyWebView(
        url: URL(string: "http://127.0.0.1:8188")!,
        language: .vi,
        accentColor: LiquidGlassPalette.cyanAccent,
        isWorkspaceActive: true,
        isComfyReelEnabled: true,
        tailscaleURL: URL(string: "https://colab-comfy.tail1234.ts.net")!,
        onOpenExternalBrowser: {},
        onPopOutComfyReel: {},
        onShowPhoneVCamQR: {}
    )
    .frame(width: 960, height: 640)
    .flxTheme(.comfyColab)
    .preferredColorScheme(.dark)
}
