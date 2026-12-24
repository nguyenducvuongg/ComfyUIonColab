import AppKit
import ComfyColabCore
import SwiftUI

/// Embedded ComfyUI desktop workspace with persistent Dual-Pane ComfyUI + ComfyReel support, split slider, and pop-out.
struct ComfyWebView: View {
    let url: URL
    let language: AppLanguage
    let accentColor: Color
    let isWorkspaceActive: Bool
    let isComfyReelEnabled: Bool
    let sessionMode: SessionMode
    let tailscaleURL: URL?
    let preferTailscaleDirect: Bool
    let reconnectAttempt: (attempt: Int, maxAttempts: Int)?
    @Binding var isToolbarCollapsed: Bool
    let isDriveDrawerOpen: Bool
    let onOpenExternalBrowser: () -> Void
    let onPopOutComfyReel: () -> Void
    let onShowPhoneVCamQR: (() -> Void)?
    let onOpenDriveExplorer: (() -> Void)?
    let onToggleDriveDrawer: (() -> Void)?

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
        sessionMode: SessionMode = .comfyUI,
        tailscaleURL: URL? = nil,
        preferTailscaleDirect: Bool = true,
        reconnectAttempt: (attempt: Int, maxAttempts: Int)? = nil,
        isToolbarCollapsed: Binding<Bool> = .constant(false),
        isDriveDrawerOpen: Bool = false,
        onOpenExternalBrowser: @escaping () -> Void,
        onPopOutComfyReel: @escaping () -> Void = {},
        onShowPhoneVCamQR: (() -> Void)? = nil,
        onOpenDriveExplorer: (() -> Void)? = nil,
        onToggleDriveDrawer: (() -> Void)? = nil
    ) {
        self.url = url
        self.language = language
        self.accentColor = accentColor
        self.isWorkspaceActive = isWorkspaceActive
        self.isComfyReelEnabled = isComfyReelEnabled
        self.sessionMode = sessionMode
        self.tailscaleURL = tailscaleURL
        self.preferTailscaleDirect = preferTailscaleDirect
        self.reconnectAttempt = reconnectAttempt
        _isToolbarCollapsed = isToolbarCollapsed
        self.isDriveDrawerOpen = isDriveDrawerOpen
        self.onOpenExternalBrowser = onOpenExternalBrowser
        self.onPopOutComfyReel = onPopOutComfyReel
        self.onShowPhoneVCamQR = onShowPhoneVCamQR
        self.onOpenDriveExplorer = onOpenDriveExplorer
        self.onToggleDriveDrawer = onToggleDriveDrawer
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
        .onChange(of: sessionMode) { _, nextMode in
            if nextMode.isTraining && workspaceMode != .comfyUI {
                workspaceMode = .comfyUI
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

            if case .loraTraining(let trainingConfig) = sessionMode {
                FLXBadge(trainingConfig.engine.displayName, variant: .primary)
                    .fixedSize(horizontal: true, vertical: false)

                if let onOpenDriveExplorer {
                    if let onToggleDriveDrawer {
                Button(action: onToggleDriveDrawer) {
                    HStack(spacing: 4) {
                        Image(systemName: "sidebar.right")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(isDriveDrawerOpen ? LiquidGlassPalette.cyanAccent : LiquidGlassPalette.textSecondary)
                        if !compactActions {
                            Text(AppStrings.text(.driveDrawerToggleButton, language: language))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(LiquidGlassPalette.textPrimary)
                                .lineLimit(1)
                        }
                    }
                    .frame(height: 24)
                    .padding(.horizontal, compactActions ? 6 : 8)
                    .background(
                        isDriveDrawerOpen
                            ? LiquidGlassPalette.cyanAccent.opacity(0.16)
                            : Color.white.opacity(0.05),
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(
                                isDriveDrawerOpen
                                    ? LiquidGlassPalette.cyanAccent.opacity(0.45)
                                    : Color.white.opacity(0.08),
                                lineWidth: 1
                            )
                    )
                }
                .buttonStyle(.plain)
                .fixedSize(horizontal: true, vertical: false)
                .help(AppStrings.text(.navDrive, language: language))
            }

            if compactActions {
                        toolbarIconButton(
                            systemImage: "externaldrive.connected.to.line.below",
                            help: AppStrings.text(.navDrive, language: language),
                            disabled: false,
                            action: onOpenDriveExplorer
                        )
                        .fixedSize(horizontal: true, vertical: false)
                    } else {
                        toolbarLabeledActionButton(
                            title: AppStrings.text(.navDrive, language: language),
                            systemImage: "externaldrive.connected.to.line.below",
                            help: AppStrings.text(.navDrive, language: language),
                            action: onOpenDriveExplorer
                        )
                        .fixedSize(horizontal: true, vertical: false)
                    }
                }
            } else {
                workspaceModeSwitcher
                    .fixedSize(horizontal: true, vertical: false)
            }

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

                if !sessionMode.isTraining, let onShowPhoneVCamQR {
                    toolbarIconButton(
                        systemImage: "qrcode",
                        help: AppStrings.text(.phoneVCamButton, language: language),
                        disabled: false,
                        action: onShowPhoneVCamQR
                    )
                    .fixedSize(horizontal: true, vertical: false)
                }
            }

            if !sessionMode.isTraining && isComfyReelEnabled {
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

            if let onToggleDriveDrawer {
                Button(action: onToggleDriveDrawer) {
                    HStack(spacing: 4) {
                        Image(systemName: "sidebar.right")
                            .font(.system(size: 10.5, weight: .semibold))
                            .foregroundStyle(isDriveDrawerOpen ? LiquidGlassPalette.cyanAccent : LiquidGlassPalette.textSecondary)
                        if !compactActions {
                            Text(AppStrings.text(.driveDrawerToggleButton, language: language))
                                .font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(LiquidGlassPalette.textPrimary)
                                .lineLimit(1)
                        }
                    }
                    .frame(height: 24)
                    .padding(.horizontal, compactActions ? 6 : 8)
                    .background(
                        isDriveDrawerOpen
                            ? LiquidGlassPalette.cyanAccent.opacity(0.16)
                            : Color.white.opacity(0.05),
                        in: RoundedRectangle(cornerRadius: 6, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 6, style: .continuous)
                            .strokeBorder(
                                isDriveDrawerOpen
                                    ? LiquidGlassPalette.cyanAccent.opacity(0.45)
                                    : Color.white.opacity(0.08),
                                lineWidth: 1
                            )
                    )
                }
                .buttonStyle(.plain)
                .fixedSize(horizontal: true, vertical: false)
                .help(AppStrings.text(.navDrive, language: language))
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
