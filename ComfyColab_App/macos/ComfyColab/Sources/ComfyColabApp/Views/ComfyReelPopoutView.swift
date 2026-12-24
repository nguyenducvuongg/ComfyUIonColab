import AppKit
import ComfyColabCore
import SwiftUI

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
