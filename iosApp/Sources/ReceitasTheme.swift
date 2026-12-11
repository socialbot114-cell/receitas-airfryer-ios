import SwiftUI
import UIKit

/// Design tokens of the 2.0 visual language. Every color adapts to light and
/// dark mode so screens never need to hard-code white or black.
enum ReceitasTheme {
    // Text colors are a bit darker (light) or lighter (dark) than the first draft so
    // small text clears the 7:1 target, not just the 4.5:1 minimum.
    static let ember = dynamic(light: 0xA63A16, dark: 0xF5916B)
    static let emberFill = dynamic(light: 0xB03E19, dark: 0xB8461A)
    static let amber = dynamic(light: 0xE08A25, dark: 0xF0A84A)
    static let herb = dynamic(light: 0x3B724B, dark: 0x82C294)
    static let background = dynamic(light: 0xFAF7F2, dark: 0x14110E)
    static let surface = dynamic(light: 0xFFFFFF, dark: 0x201C18)
    static let tint = dynamic(light: 0xF3EBDF, dark: 0x2D2722)
    static let ink = dynamic(light: 0x2A1F18, dark: 0xF6F0E8)
    static let inkSecondary = dynamic(light: 0x5A4F47, dark: 0xC9BFB5)
    static let hairline = dynamic(light: 0xEADFD2, dark: 0x37302A)
    static let accent = ember

    static let contentMaxWidth: CGFloat = 1_080
    static let cardRadius: CGFloat = 22

    /// Serif headline that still follows the user's Dynamic Type setting.
    static func serif(_ style: Font.TextStyle, weight: Font.Weight = .bold) -> Font {
        .system(style, design: .serif, weight: weight)
    }

    private static func dynamic(light: UInt32, dark: UInt32) -> Color {
        Color(UIColor { traits in
            let hex = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(
                red: CGFloat((hex >> 16) & 0xFF) / 255,
                green: CGFloat((hex >> 8) & 0xFF) / 255,
                blue: CGFloat(hex & 0xFF) / 255,
                alpha: 1
            )
        })
    }
}
