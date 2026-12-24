import AppKit
import ComfyColabCore
import SwiftUI

/// Color palette and tokens for the Dark-Mode-only Obsidian & Liquid Glass visual system.
enum LiquidGlassPalette {
    static let obsidianTop = Color(red: 0.000, green: 0.000, blue: 0.000)       // #000000
    static let obsidianMid = Color(red: 0.020, green: 0.020, blue: 0.024)       // #050506
    static let obsidianBottom = Color(red: 0.035, green: 0.035, blue: 0.043)    // #09090B
    static let consoleBackground = Color(red: 0.016, green: 0.016, blue: 0.020) // #040405
    static let solidSurface = Color(red: 0.059, green: 0.059, blue: 0.067)      // #0F0F11

    static let hairline = Color.white.opacity(0.10)
    static let hairlineHighContrast = Color.white.opacity(0.20)
    static let textPrimary = Color.white.opacity(0.95)
    static let textSecondary = Color.white.opacity(0.68)
    static let textTertiary = Color.white.opacity(0.45)

    static let indigoAccent = Color(red: 0.640, green: 0.640, blue: 0.680)
    static let cyanAccent = Color(red: 0.22, green: 0.74, blue: 0.97)
    static let amberAccent = Color(red: 0.96, green: 0.65, blue: 0.14)
    static let emeraldAccent = Color(red: 0.07, green: 0.76, blue: 0.54)
    static let orangeAccent = Color(red: 0.98, green: 0.56, blue: 0.22)
    static let redAccent = Color(red: 0.95, green: 0.28, blue: 0.28)
    static let slateAccent = Color(red: 0.58, green: 0.64, blue: 0.72)
}

/// Shared dark-mode numeric and duration formatting helpers.
enum LiquidGlassFormatters {
    static func formatGB(_ bytes: Int64) -> String {
        let gb = Double(max(0, bytes)) / 1_073_741_824.0
        return String(format: "%.1f GB", gb)
    }

    static func formatPercent(_ ratio: Double) -> String {
        let clamped = max(0, min(1, ratio))
        return "\(Int((clamped * 100).rounded()))%"
    }

    static func formatDuration(_ seconds: TimeInterval, includeHours: Bool = false) -> String {
        let total = max(0, Int(seconds.rounded(.down)))
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        if includeHours || hours > 0 {
            return String(format: "%02d:%02d:%02d", hours, minutes, secs)
        }
        return String(format: "%02d:%02d", minutes, secs)
    }

    static func formatComputeUnits(_ value: Double) -> String {
        String(format: "%.2f CU", value)
    }

    static func formatBurnRate(_ rate: Double) -> String {
        String(format: "%.2f/hr", rate)
    }
}

extension AppState {
    var accentColor: Color {
        switch self {
        case .idle:
            return LiquidGlassPalette.indigoAccent
        case .preFlight:
            return LiquidGlassPalette.cyanAccent
        case .waitingForColabAuth, .provisioning, .waitingForDriveAuth, .bootstrapping:
            return LiquidGlassPalette.amberAccent
        case .ready:
            return LiquidGlassPalette.emeraldAccent
        case .reconnecting:
            return LiquidGlassPalette.orangeAccent
        case .stopping:
            return LiquidGlassPalette.slateAccent
        case .error:
            return LiquidGlassPalette.redAccent
        }
    }

    var symbolName: String {
        switch self {
        case .idle:
            return "sparkles"
        case .preFlight:
            return "checkmark.shield"
        case .waitingForColabAuth, .waitingForDriveAuth:
            return "person.badge.key.fill"
        case .provisioning:
            return "cpu"
        case .bootstrapping:
            return "arrow.triangle.2.circlepath"
        case .ready:
            return "bolt.horizontal.circle.fill"
        case .reconnecting:
            return "wifi.exclamationmark"
        case .stopping:
            return "stop.circle"
        case .error:
            return "exclamationmark.triangle.fill"
        }
    }

    func localizedStatusTitle(language: AppLanguage) -> String {
        switch self {
        case .idle:
            return AppStrings.text(.statusIdle, language: language)
        case .preFlight:
            return AppStrings.text(.statusPreFlight, language: language)
        case .waitingForColabAuth:
            return AppStrings.text(.statusWaitingForColabAuth, language: language)
        case .provisioning:
            return AppStrings.text(.statusProvisioning, language: language)
        case .waitingForDriveAuth:
            return AppStrings.text(.statusWaitingForDriveAuth, language: language)
        case .bootstrapping:
            return AppStrings.text(.statusBootstrapping, language: language)
        case .ready:
            return AppStrings.text(.statusReady, language: language)
        case .reconnecting:
            return AppStrings.text(.statusReconnecting, language: language)
        case .stopping:
            return AppStrings.text(.statusStopping, language: language)
        case .error:
            return AppStrings.text(.statusError, language: language)
        }
    }

    /// 0..4 macro pipeline step for the 4-stage progress card.
    var macroStageIndex: Int {
        switch self {
        case .idle, .error:
            return 0
        case .preFlight, .waitingForColabAuth:
            return 1
        case .provisioning:
            return 2
        case .waitingForDriveAuth:
            return 3
        case .bootstrapping, .reconnecting, .stopping:
            return 4
        case .ready:
            return 5
        }
    }
}

/// Dark Obsidian canvas with subtle state-reactive radial glow behind floating Liquid Glass controls.
struct LiquidGlassCanvasBackdrop: View {
    let accentColor: Color
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            LinearGradient(
                colors: [
                    LiquidGlassPalette.obsidianTop,
                    LiquidGlassPalette.obsidianMid,
                    LiquidGlassPalette.obsidianBottom
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Canvas(rendersAsynchronously: true) { context, size in
                let step: CGFloat = 24
                let dotSize: CGFloat = 1.25
                let dotColor = Color.white.opacity(0.035)
                var y: CGFloat = 12
                while y < size.height {
                    var x: CGFloat = 12
                    while x < size.width {
                        context.fill(
                            Path(ellipseIn: CGRect(x: x, y: y, width: dotSize, height: dotSize)),
                            with: .color(dotColor)
                        )
                        x += step
                    }
                    y += step
                }
            }
            .allowsHitTesting(false)

            RadialGradient(
                colors: [accentColor.opacity(0.06), .clear],
                center: .topTrailing,
                startRadius: 20,
                endRadius: 520
            )
            .animation(reduceMotion ? nil : .easeInOut(duration: 0.6), value: accentColor)
        }
        .ignoresSafeArea()
    }
}

/// Groups sibling Liquid Glass surfaces on macOS 26+ while keeping clean layout on macOS 14–15.
struct LiquidGlassContainer<Content: View>: View {
    private let spacing: CGFloat
    private let content: Content

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    init(spacing: CGFloat = 12, @ViewBuilder content: () -> Content) {
        self.spacing = spacing
        self.content = content()
    }

    var body: some View {
        if #available(macOS 26.0, *), !reduceTransparency {
            GlassEffectContainer(spacing: spacing) {
                content
            }
        } else {
            content
        }
    }
}

private struct LiquidGlassPillModifier: ViewModifier {
    let tint: Color?
    let interactive: Bool

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency

    func body(content: Content) -> some View {
        let shape = Capsule(style: .continuous)

        if reduceTransparency {
            content
                .background(
                    (tint ?? LiquidGlassPalette.solidSurface).opacity(tint == nil ? 1.0 : 0.22),
                    in: shape
                )
                .overlay(shape.strokeBorder((tint ?? .white).opacity(0.28), lineWidth: 1))
        } else if #available(macOS 26.0, *) {
            let baseGlass: Glass = {
                if let tint {
                    return .regular.tint(tint.opacity(0.22)).interactive(interactive)
                }
                return .regular.tint(Color.black.opacity(0.45)).interactive(interactive)
            }()
            content.glassEffect(baseGlass, in: shape)
        } else {
            content
                .background(.ultraThinMaterial, in: shape)
                .background(
                    shape.fill(LiquidGlassPalette.solidSurface.opacity(0.82))
                )
                .background(
                    shape.fill((tint ?? Color.clear).opacity(0.18))
                )
                .overlay(
                    shape.strokeBorder((tint ?? .white).opacity(tint == nil ? 0.14 : 0.30), lineWidth: 1)
                )
        }
    }
}

extension View {
    func liquidGlassPill(tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(LiquidGlassPillModifier(tint: tint, interactive: interactive))
    }
}

// MARK: - v2.1 Dark Elevated Card & Chrome Separation

extension LiquidGlassPalette {
    static let borderSubtle = Color.white.opacity(0.09)
    static let borderFocus = Color.white.opacity(0.18)
}

private struct LiquidGlassChromeModifier: ViewModifier {
    let cornerRadius: CGFloat
    let tint: Color?

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        #if compiler(>=6.2)
        if #available(macOS 26.0, *) {
            content
                .glassEffect(
                    .regular.tint(Color.black.opacity(0.42)),
                    in: shape
                )
                .overlay(
                    shape.strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
                )
        } else {
            fallbackChrome(content: content, shape: shape)
        }
        #else
        fallbackChrome(content: content, shape: shape)
        #endif
    }

    @ViewBuilder
    private func fallbackChrome(content: Content, shape: RoundedRectangle) -> some View {
        content
            .background(.ultraThinMaterial, in: shape)
            .background(
                LiquidGlassPalette.solidSurface.opacity(0.92),
                in: shape
            )
            .overlay(
                shape.strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
            )
            .shadow(color: Color.black.opacity(0.45), radius: 16, x: 0, y: 8)
    }
}

extension View {
    /// Applies translucent Liquid Glass chrome reserved for floating HUD bars and navigation pills.
    func liquidGlassChrome(cornerRadius: CGFloat = 16, tint: Color? = nil) -> some View {
        modifier(LiquidGlassChromeModifier(cornerRadius: cornerRadius, tint: tint))
    }
}

extension GPUType {
    var vramSpecBadge: String {
        switch self {
        case .t4: return "16 GB VRAM"
        case .l4: return "24 GB VRAM"
        case .g4: return "GPU Cloud"
        case .a100: return "40–80 GB"
        case .h100: return "80 GB HBM3"
        }
    }

    func tierSubtitle(language: AppLanguage) -> String {
        switch (self, language) {
        case (.t4, .vi): return "Tiết kiệm Compute, hợp SD1.5 / Flux nhẹ"
        case (.t4, .en): return "Budget tier, great for SD1.5 & light workflows"
        case (.l4, .vi): return "Cân bằng hiệu năng cho SDXL & Flux"
        case (.l4, .en): return "Balanced speed & VRAM for SDXL & Flux"
        case (.g4, .vi): return "Tùy chọn GPU Colab bổ sung (G4)"
        case (.g4, .en): return "Additional Colab cloud GPU option (G4)"
        case (.a100, .vi): return "Tốc độ cao cho Wan / Video & LoRA"
        case (.a100, .en): return "High throughput for video & heavy LoRA"
        case (.h100, .vi): return "Hiệu năng tối đa cho tác vụ lớn"
        case (.h100, .en): return "Maximum speed for heavyweight pipelines"
        }
    }
}

/// Displays the ComfyColab logo avatar from Assets.xcassets with a gradient SF Symbol fallback in SwiftPM builds.
struct BrandAvatarIconView: View {
    let size: CGFloat
    let cornerRadius: CGFloat
    var fallbackTint: Color = LiquidGlassPalette.cyanAccent

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        Group {
            if let nsImage = NSImage(named: NSImage.Name("BrandAvatar"))
                ?? Bundle.main.image(forResource: NSImage.Name("BrandAvatar"))
                ?? NSImage(named: NSImage.Name("AppIcon"))
                ?? Bundle.main.image(forResource: NSImage.Name("AppIcon")) {
                Image(nsImage: nsImage)
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fill)
            } else {
                ZStack {
                    LinearGradient(
                        colors: [
                            LiquidGlassPalette.obsidianTop,
                            LiquidGlassPalette.solidSurface,
                            fallbackTint.opacity(0.30)
                        ],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )

                    Image(systemName: "sparkles.rectangle.stack.fill")
                        .font(.system(size: size * 0.48, weight: .semibold))
                        .foregroundStyle(fallbackTint)
                }
            }
        }
        .frame(width: size, height: size)
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(Color.white.opacity(0.18), lineWidth: 0.75)
        )
    }
}

/// Custom `FLXCardStyle` rendering ComfyColab's Obsidian matte card with optional state tint glow.
@MainActor
struct FLXComfyCardStyle: FLXCardStyle {
    let tint: Color?
    let padding: CGFloat
    let spacing: CGFloat

    init(tint: Color? = nil, padding: CGFloat = FLXSpacing.lg, spacing: CGFloat = FLXSpacing.md) {
        self.tint = tint
        self.padding = padding
        self.spacing = spacing
    }

    func makeBody(configuration: Configuration) -> some View {
        FLXComfyCardStyleBody(
            configuration: configuration,
            tint: tint,
            padding: padding,
            spacing: spacing
        )
    }
}

private struct FLXComfyCardStyleBody: View {
    @Environment(\.flxTheme) private var theme

    let configuration: FLXCardStyleConfiguration
    let tint: Color?
    let padding: CGFloat
    let spacing: CGFloat

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: theme.radius.lg, style: .continuous)
        VStack(alignment: .leading, spacing: spacing) {
            configuration.content
        }
        .padding(padding)
        .background {
            ZStack {
                shape.fill(theme.colors.card)
                if let tint {
                    LinearGradient(
                        colors: [tint.opacity(0.05), Color.clear],
                        startPoint: .topLeading,
                        endPoint: .bottomTrailing
                    )
                    .clipShape(shape)
                }
            }
        }
        .overlay(
            shape.strokeBorder(
                LinearGradient(
                    colors: tint.map { [$0.opacity(0.34), $0.opacity(0.08)] }
                        ?? [Color.white.opacity(0.16), Color.white.opacity(0.04)],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: FLXBorderWidth.thin
            )
        )
        .clipShape(shape)
        .shadow(color: Color.black.opacity(0.55), radius: 14, x: 0, y: 6)
    }
}

extension String {
    /// Extracts up to 2 uppercase initials from an email local part for `FLXAvatarFallback`.
    var emailInitials: String {
        let localPart = split(separator: "@", maxSplits: 1).first.map(String.init) ?? self
        let tokens = localPart
            .split(whereSeparator: { $0 == "." || $0 == "_" || $0 == "-" || $0 == "+" })
            .filter { !$0.isEmpty }
        if tokens.count >= 2,
           let first = tokens[0].first,
           let second = tokens[1].first {
            return String([first, second]).uppercased()
        }
        let cleaned = localPart.filter { $0.isLetter || $0.isNumber }
        let initials = String(cleaned.prefix(2)).uppercased()
        return initials.isEmpty ? "CC" : initials
    }
}
