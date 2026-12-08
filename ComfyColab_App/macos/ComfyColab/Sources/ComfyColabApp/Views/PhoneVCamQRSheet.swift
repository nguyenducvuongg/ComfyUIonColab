import AppKit
import ComfyColabCore
import CoreImage
import CoreImage.CIFilterBuiltins
import SwiftUI

/// Target web app displayed in the Phone VCam QR sheet.
enum PhoneVCamQRTarget: String, CaseIterable, Identifiable {
    case comfyReel
    case comfyUI

    var id: String { rawValue }

    func title(language: AppLanguage) -> String {
        switch self {
        case .comfyReel:
            return AppStrings.text(.phoneVCamTargetComfyReel, language: language)
        case .comfyUI:
            return AppStrings.text(.phoneVCamTargetComfyUI, language: language)
        }
    }
}

/// Modal sheet rendering a crisp high-contrast QR code for connecting a mobile phone over Tailscale Serve.
struct PhoneVCamQRSheet: View {
    let tailscaleURL: URL
    let language: AppLanguage
    let isComfyReelEnabled: Bool
    @Environment(\.dismiss) private var dismiss

    @State private var selectedTarget: PhoneVCamQRTarget
    @State private var copiedFeedback: Bool = false

    init(
        tailscaleURL: URL,
        language: AppLanguage,
        isComfyReelEnabled: Bool
    ) {
        self.tailscaleURL = tailscaleURL
        self.language = language
        self.isComfyReelEnabled = isComfyReelEnabled
        _selectedTarget = State(initialValue: isComfyReelEnabled ? .comfyReel : .comfyUI)
    }

    private var activeURL: URL {
        switch selectedTarget {
        case .comfyReel:
            return WebViewNavigationHelper.comfyReelURL(from: tailscaleURL)
        case .comfyUI:
            return tailscaleURL
        }
    }

    private var isSecureHTTPS: Bool {
        activeURL.scheme?.lowercased() == "https"
    }

    var body: some View {
        ZStack {
            LiquidGlassCanvasBackdrop(accentColor: LiquidGlassPalette.cyanAccent)

            VStack(alignment: .leading, spacing: 16) {
                headerRow

                Picker(AppStrings.text(.phoneVCamTargetLabel, language: language), selection: $selectedTarget) {
                    ForEach(PhoneVCamQRTarget.allCases) { target in
                        Text(target.title(language: language)).tag(target)
                    }
                }
                .pickerStyle(.segmented)
                .labelsHidden()

                qrCard

                statusPill

                urlBox

                Text(AppStrings.text(.phoneVCamSetupGuide, language: language))
                    .flxFont(.footnote)
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .lineSpacing(3)

                footerActions
            }
            .padding(22)
        }
        .frame(width: 460)
        .flxTheme(.comfyColab)
        .preferredColorScheme(.dark)
    }

    private var headerRow: some View {
        HStack(alignment: .top, spacing: 12) {
            ZStack {
                Circle()
                    .fill(LiquidGlassPalette.cyanAccent.opacity(0.16))
                    .frame(width: 40, height: 40)
                Image(systemName: "iphone.and.arrow.forward.outward")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(LiquidGlassPalette.cyanAccent)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(AppStrings.text(.phoneVCamSheetTitle, language: language))
                    .flxFont(.title3, weight: .bold)
                    .foregroundStyle(LiquidGlassPalette.textPrimary)

                Text(AppStrings.text(.phoneVCamSheetSubtitle, language: language))
                    .flxFont(.footnote)
                    .foregroundStyle(LiquidGlassPalette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var qrCard: some View {
        HStack {
            Spacer()
            ZStack {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.white)
                    .frame(width: 212, height: 212)
                    .shadow(color: LiquidGlassPalette.cyanAccent.opacity(0.18), radius: 16, y: 4)

                if let qrImage = Self.generateQRCodeImage(from: activeURL.absoluteString, size: 184) {
                    Image(nsImage: qrImage)
                        .interpolation(.none)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 184, height: 184)
                        .accessibilityLabel("QR code for \(activeURL.absoluteString)")
                } else {
                    Image(systemName: "qrcode")
                        .font(.system(size: 64))
                        .foregroundStyle(.black)
                }
            }
            Spacer()
        }
        .padding(.vertical, 4)
    }

    private var statusPill: some View {
        let tint = isSecureHTTPS ? LiquidGlassPalette.emeraldAccent : LiquidGlassPalette.amberAccent
        let icon = isSecureHTTPS ? "lock.shield.fill" : "exclamationmark.triangle.fill"
        let textKey: AppStringKey = isSecureHTTPS ? .phoneVCamHttpsBadge : .phoneVCamHttpWarning

        return HStack(alignment: .top, spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(tint)
            Text(AppStrings.text(textKey, language: language))
                .flxFont(.caption, weight: .medium)
                .foregroundStyle(LiquidGlassPalette.textPrimary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .frame(maxWidth: .infinity, alignment: .leading)
        .liquidGlassChrome(cornerRadius: 12, tint: tint)
    }

    private var urlBox: some View {
        HStack(spacing: 8) {
            Text(activeURL.absoluteString)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .foregroundStyle(LiquidGlassPalette.cyanAccent)
                .textSelection(.enabled)
                .lineLimit(1)
                .truncationMode(.middle)

            Spacer(minLength: 6)

            FLXButton(
                copiedFeedback
                    ? AppStrings.text(.phoneVCamCopiedToast, language: language)
                    : AppStrings.text(.phoneVCamCopyURLButton, language: language),
                systemImage: copiedFeedback ? "checkmark" : "doc.on.doc",
                variant: .secondary
            ) {
                NSPasteboard.general.clearContents()
                NSPasteboard.general.setString(activeURL.absoluteString, forType: .string)
                copiedFeedback = true
                Task { @MainActor in
                    try? await Task.sleep(nanoseconds: 1_800_000_000)
                    copiedFeedback = false
                }
            }
            .controlSize(.small)
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .liquidGlassChrome(cornerRadius: 12, tint: LiquidGlassPalette.cyanAccent)
    }

    private var footerActions: some View {
        HStack {
            FLXButton(
                AppStrings.text(.phoneVCamOpenBrowserButton, language: language),
                systemImage: "safari",
                variant: .outline
            ) {
                NSWorkspace.shared.open(activeURL)
            }

            Spacer()

            FLXButton(AppStrings.text(.downloaderCloseButton, language: language), variant: .primary) {
                dismiss()
            }
        }
    }

    /// Renders a crisp nearest-neighbor QR `NSImage` using macOS CoreImage without third-party dependencies.
    private static func generateQRCodeImage(from string: String, size: CGFloat) -> NSImage? {
        guard let data = string.data(using: .utf8) else { return nil }
        let filter = CIFilter.qrCodeGenerator()
        filter.message = data
        filter.correctionLevel = "M"

        guard let outputImage = filter.outputImage else { return nil }
        let extent = outputImage.extent.integral
        guard extent.width > 0, extent.height > 0 else { return nil }

        let context = CIContext()
        guard let cgImage = context.createCGImage(outputImage, from: extent) else { return nil }

        let targetSize = NSSize(width: size, height: size)
        let image = NSImage(size: targetSize)
        image.lockFocus()
        NSGraphicsContext.current?.imageInterpolation = .none
        let srcRect = NSRect(origin: .zero, size: NSSize(width: cgImage.width, height: cgImage.height))
        let dstRect = NSRect(origin: .zero, size: targetSize)
        NSImage(cgImage: cgImage, size: srcRect.size).draw(in: dstRect, from: srcRect, operation: .copy, fraction: 1.0)
        image.unlockFocus()
        return image
    }
}

#if DEBUG
#Preview("Phone VCam QR") {
    PhoneVCamQRSheet(
        tailscaleURL: URL(string: "https://colab-comfy.tail1234.ts.net")!,
        language: .vi,
        isComfyReelEnabled: true
    )
}
#endif
