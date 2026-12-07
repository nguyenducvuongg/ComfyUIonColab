import SwiftUI

extension FLXTheme {
    /// Obsidian Studio dark-only theme tailored for ComfyColab on macOS.
    public static let comfyColab = FLXTheme(
        colors: FLXColorTokens(
            background: Color(red: 0.035, green: 0.043, blue: 0.063),
            foreground: Color.white.opacity(0.95),
            card: Color(red: 0.078, green: 0.098, blue: 0.145),
            cardForeground: Color.white.opacity(0.95),
            popover: Color(red: 0.086, green: 0.106, blue: 0.157),
            popoverForeground: Color.white.opacity(0.95),
            primary: Color(red: 0.380, green: 0.431, blue: 0.961),
            primaryForeground: .white,
            secondary: Color.white.opacity(0.08),
            secondaryForeground: Color.white.opacity(0.92),
            muted: Color.white.opacity(0.05),
            mutedForeground: Color.white.opacity(0.64),
            accent: Color(red: 0.220, green: 0.740, blue: 0.970).opacity(0.16),
            accentForeground: Color(red: 0.220, green: 0.740, blue: 0.970),
            destructive: Color(red: 0.950, green: 0.280, blue: 0.280),
            destructiveForeground: .white,
            border: Color.white.opacity(0.11),
            input: Color.white.opacity(0.16),
            ring: Color(red: 0.380, green: 0.431, blue: 0.961),
            tint: Color(red: 0.380, green: 0.431, blue: 0.961)
        ),
        radius: FLXRadiusScale(base: 14)
    )
}
