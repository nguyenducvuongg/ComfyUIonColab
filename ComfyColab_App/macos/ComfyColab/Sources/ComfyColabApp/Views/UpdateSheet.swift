import AppKit
import ComfyColabCore
import SwiftUI

struct UpdateSheet: View {
    @ObservedObject var controller: AppController
    @ObservedObject var orchestrator: ColabOrchestrator
    @ObservedObject var updateService: AppUpdateService
    @Environment(\.dismiss) private var dismiss

    private var language: AppLanguage {
        orchestrator.settings.language
    }

    private var currentVersion: String {
        AppUpdateService.currentBundleVersionString
    }

    private var isUpdateInstallBlocked: Bool {
        orchestrator.state.isActiveSession || orchestrator.canForceStopRemoteRuntime
    }

    private var isBusyTransfer: Bool {
        switch updateService.state {
        case .checking, .downloading, .installing:
            return true
        default:
            return false
        }
    }

    private var availableReleaseForAction: AppReleaseInfo? {
        switch updateService.state {
        case .available(let release):
            return release
        case .failed:
            return updateService.availableRelease
        default:
            return nil
        }
    }

    private var stateTint: Color {
        switch updateService.state {
        case .available, .downloading, .installing:
            return LiquidGlassPalette.indigoAccent
        case .upToDate, .openedInstaller:
            return LiquidGlassPalette.emeraldAccent
        case .failed:
            return LiquidGlassPalette.redAccent
        case .idle, .checking:
            return LiquidGlassPalette.cyanAccent
        }
    }

    private var targetGitHubURL: URL {
        switch updateService.state {
        case .available(let release),
             .downloading(let release, _),
             .installing(let release),
             .openedInstaller(let release, _):
            return release.htmlURL
        default:
            return updateService.availableRelease?.htmlURL ?? AppUpdateService.releasesPageURL
        }
    }

    var body: some View {
        ZStack {
            LiquidGlassCanvasBackdrop(accentColor: stateTint)

            FLXCard {
                headerView
                stateContentCard
                footerView
            }
            .flxCardStyle(FLXComfyCardStyle(tint: stateTint, padding: 24, spacing: 18))
            .padding(20)
        }
        .frame(width: 540)
        .fixedSize(horizontal: false, vertical: true)
        .preferredColorScheme(.dark)
        .flxTheme(.comfyColab)
        .interactiveDismissDisabled(isBusyTransfer)
    }

    private var headerView: some View {
        HStack(spacing: 12) {
            BrandAvatarIconView(
                size: 40,
                cornerRadius: 10,
                fallbackTint: stateTint
            )

            VStack(alignment: .leading, spacing: 4) {
                Text(AppStrings.text(.updateSheetTitle, language: language))
                    .flxFont(.title3, weight: .bold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                HStack(spacing: 6) {
                    FLXBadge("v\(currentVersion)", variant: .secondary)
                        .monospacedDigit()

                    if let release = updateService.availableRelease {
                        Image(systemName: "arrow.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(LiquidGlassPalette.textTertiary)

                        FLXBadge("v\(release.version.description)", variant: .primary)
                            .monospacedDigit()
                    }
                }
            }

            Spacer()
        }
    }

    private var stateContentCard: some View {
        FLXCard {
            VStack(alignment: .leading, spacing: 12) {
                switch updateService.state {
                case .idle, .checking:
                    HStack(spacing: 10) {
                        FLXProgressView()
                            .controlSize(.small)
                        Text(AppStrings.text(.updateCheckingStatus, language: language))
                            .flxFont(.subheadline, weight: .medium)
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                    }

                case .upToDate(let version, _):
                    HStack(spacing: 10) {
                        Image(systemName: "checkmark.seal.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(AppStrings.text(.updateUpToDateStatus, language: language))
                                .flxFont(.subheadline, weight: .semibold)
                                .foregroundStyle(LiquidGlassPalette.textPrimary)
                            Text("\(AppStrings.text(.updateCurrentVersionLabel, language: language)): v\(version)")
                                .flxFont(.caption)
                                .foregroundStyle(LiquidGlassPalette.textSecondary)
                        }
                    }

                case .available(let release):
                    availableReleaseBody(release: release)

                case .downloading(let release, let progress):
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text(AppStrings.text(.updateDownloadingStatus, language: language))
                                .flxFont(.subheadline, weight: .medium)
                                .foregroundStyle(LiquidGlassPalette.textPrimary)
                            Spacer()
                            Text("\(Int((progress * 100).rounded()))%")
                                .font(.system(size: 12, weight: .bold).monospacedDigit())
                                .foregroundStyle(LiquidGlassPalette.cyanAccent)
                        }
                        FLXProgressView(value: progress, variant: .primary)
                        Text("\(release.dmgAssetName) · \(ByteCountFormatter.string(fromByteCount: release.dmgSizeBytes, countStyle: .file))")
                            .flxFont(.caption)
                            .foregroundStyle(LiquidGlassPalette.textTertiary)
                    }

                case .installing(let release):
                    HStack(spacing: 10) {
                        FLXProgressView()
                            .controlSize(.small)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(AppStrings.text(.updateInstallingStatus, language: language))
                                .flxFont(.subheadline, weight: .medium)
                                .foregroundStyle(LiquidGlassPalette.textPrimary)
                            Text("ComfyColab v\(release.version.description)")
                                .flxFont(.caption)
                                .foregroundStyle(LiquidGlassPalette.textSecondary)
                        }
                    }

                case .openedInstaller(let release, let dmgURL):
                    HStack(alignment: .top, spacing: 10) {
                        Image(systemName: "checkmark.circle.fill")
                            .font(.system(size: 18))
                            .foregroundStyle(LiquidGlassPalette.emeraldAccent)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(AppStrings.text(.updateOpenedDMGHint, language: language))
                                .flxFont(.subheadline)
                                .foregroundStyle(LiquidGlassPalette.textPrimary)
                                .fixedSize(horizontal: false, vertical: true)
                            Text("\(release.dmgAssetName) (\(dmgURL.path))")
                                .font(.system(size: 11, design: .monospaced))
                                .foregroundStyle(LiquidGlassPalette.textTertiary)
                                .lineLimit(2)
                                .truncationMode(.middle)
                        }
                    }

                case .failed(let message):
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(alignment: .top, spacing: 8) {
                            Image(systemName: "exclamationmark.triangle.fill")
                                .font(.system(size: 14))
                                .foregroundStyle(LiquidGlassPalette.redAccent)
                            Text(message)
                                .flxFont(.subheadline, weight: .medium)
                                .foregroundStyle(LiquidGlassPalette.redAccent)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        if let release = updateService.availableRelease {
                            availableReleaseBody(release: release)
                        }
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .flxCardStyle(FLXComfyCardStyle(padding: 16))
    }

    @ViewBuilder
    private func availableReleaseBody(release: AppReleaseInfo) -> some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Text(AppStrings.text(.updateAvailableStatus, language: language))
                    .flxFont(.subheadline, weight: .semibold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)
                Spacer()
                if release.dmgSizeBytes > 0 {
                    Text(ByteCountFormatter.string(fromByteCount: release.dmgSizeBytes, countStyle: .file))
                        .font(.system(size: 11, weight: .medium).monospacedDigit())
                        .foregroundStyle(LiquidGlassPalette.textTertiary)
                }
            }

            if !release.releaseNotes.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text(AppStrings.text(.updateReleaseNotesTitle, language: language))
                        .flxFont(.caption, weight: .semibold)
                        .foregroundStyle(LiquidGlassPalette.textSecondary)

                    ScrollView {
                        Text(release.releaseNotes)
                            .font(.system(size: 12))
                            .foregroundStyle(LiquidGlassPalette.textPrimary)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .textSelection(.enabled)
                    }
                    .frame(minHeight: 80, maxHeight: 150)
                    .padding(10)
                    .background(
                        LiquidGlassPalette.consoleBackground,
                        in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                            .strokeBorder(LiquidGlassPalette.hairline, lineWidth: 1)
                    )
                }
            }

            if isUpdateInstallBlocked {
                HStack(spacing: 8) {
                    Image(systemName: "bolt.circle.fill")
                        .font(.system(size: 13))
                        .foregroundStyle(LiquidGlassPalette.amberAccent)
                    Text(AppStrings.text(.updateBlockedByActiveSession, language: language))
                        .flxFont(.caption, weight: .medium)
                        .foregroundStyle(LiquidGlassPalette.amberAccent)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    LiquidGlassPalette.amberAccent.opacity(0.10),
                    in: RoundedRectangle(cornerRadius: 10, style: .continuous)
                )
            }
        }
    }

    private var footerView: some View {
        LiquidGlassContainer(spacing: 10) {
            HStack(spacing: 10) {
                FLXButton(AppStrings.text(.downloaderCloseButton, language: language), variant: .outline) {
                    dismiss()
                }
                .disabled(isBusyTransfer)
                .keyboardShortcut(.cancelAction)

                FLXButton(
                    AppStrings.text(.updateOpenReleasePageButton, language: language),
                    systemImage: "safari",
                    variant: .outline
                ) {
                    NSWorkspace.shared.open(targetGitHubURL)
                }

                Spacer()

                if let release = availableReleaseForAction {
                    FLXButton(
                        AppStrings.text(.updateInstallAndRelaunchButton, language: language),
                        systemImage: "arrow.down.circle.fill",
                        variant: .primary
                    ) {
                        Task {
                            await updateService.downloadAndInstall(release, language: language) {
                                NSApp.terminate(nil)
                            }
                        }
                    }
                    .disabled(isUpdateInstallBlocked || isBusyTransfer)
                    .keyboardShortcut(.defaultAction)
                } else {
                    FLXButton(
                        AppStrings.text(.updateCheckButton, language: language),
                        systemImage: "arrow.clockwise",
                        variant: .secondary
                    ) {
                        Task {
                            await updateService.checkForUpdates(userInitiated: true, language: language)
                        }
                    }
                    .disabled(isBusyTransfer)
                    .keyboardShortcut(.defaultAction)
                }
            }
        }
    }
}

#if DEBUG
#Preview("App Update Sheet") {
    let controller = AppController(
        orchestrator: ColabOrchestrator(
            settings: .default,
            autoOpenBrowserOnReady: false
        )
    )
    return UpdateSheet(
        controller: controller,
        orchestrator: controller.orchestrator,
        updateService: controller.updateService
    )
    .flxTheme(.comfyColab)
    .preferredColorScheme(.dark)
}
#endif
