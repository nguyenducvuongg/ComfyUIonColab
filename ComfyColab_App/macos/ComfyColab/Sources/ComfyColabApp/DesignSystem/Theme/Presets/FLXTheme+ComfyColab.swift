import SwiftUI

extension FLXTheme {
    /// Black Tech Noir dark-only theme tailored for ComfyColab on macOS.
    public static let comfyColab = FLXTheme(
        colors: FLXColorTokens(
            background: Color(red: 0.000, green: 0.000, blue: 0.000),
            foreground: Color.white.opacity(0.95),
            card: Color(red: 0.035, green: 0.035, blue: 0.043),
            cardForeground: Color.white.opacity(0.95),
            popover: Color(red: 0.067, green: 0.067, blue: 0.075),
            popoverForeground: Color.white.opacity(0.95),
            primary: Color(red: 0.961, green: 0.961, blue: 0.969),
            primaryForeground: Color(red: 0.035, green: 0.035, blue: 0.043),
            secondary: Color(red: 0.098, green: 0.098, blue: 0.110),
            secondaryForeground: Color.white.opacity(0.94),
            muted: Color(red: 0.075, green: 0.075, blue: 0.086),
            mutedForeground: Color(red: 0.631, green: 0.631, blue: 0.667),
            accent: Color(red: 0.133, green: 0.827, blue: 0.933).opacity(0.14),
            accentForeground: Color(red: 0.133, green: 0.827, blue: 0.933),
            destructive: Color(red: 0.910, green: 0.275, blue: 0.294),
            destructiveForeground: .white,
            border: Color.white.opacity(0.12),
            input: Color.white.opacity(0.18),
            ring: Color(red: 0.133, green: 0.827, blue: 0.933).opacity(0.55),
            tint: Color(red: 0.133, green: 0.827, blue: 0.933)
        ),
        radius: FLXRadiusScale(base: 14)
    )
}
