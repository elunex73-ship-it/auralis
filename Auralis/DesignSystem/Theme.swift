import SwiftUI
import UIKit

/// Shared tokens for spacing, type, and color. All fonts use system text
/// styles so Dynamic Type works without extra work in each view.
enum Theme {
    // Brand color. `accent` is used for tinting icons and text and is adjusted
    // for both appearances; `controlTint` is darker so white glyphs on a
    // tinted control keep strong contrast.
    static let accent = Color(light: 0xC7244D, dark: 0xFF8AA3)
    static let controlTint = Color(hex: 0xB81F45)
    static let accentSecondary = Color(light: 0x5236C8, dark: 0xB3A2FF)

    static let pagePadding: CGFloat = 20
    static let sectionSpacing: CGFloat = 28
    static let cardCornerRadius: CGFloat = 26
    static let artworkCornerRadius: CGFloat = 22

    static let opaqueSurface = Color(light: 0xF7F4F8, dark: 0x1B1820)
    static var opaqueBorder: Color { Color.primary.opacity(0.14) }
    static let groupedBackground = Color(uiColor: .systemGroupedBackground)

    static let heroGradient = LinearGradient(
        colors: [Color(hex: 0x1A102E), Color(hex: 0x3D1B5C), Color(hex: 0x7A1F45)],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let accentGradient = LinearGradient(
        colors: [Color(hex: 0xC7244D), Color(hex: 0x7C3AED)],
        startPoint: .leading,
        endPoint: .trailing
    )

    static func rounded(_ style: Font.TextStyle, weight: Font.Weight = .semibold) -> Font {
        .system(style, design: .rounded, weight: weight)
    }

    /// Horizontal padding for artwork in dense rows and cards.
    static let compactCornerRadius: CGFloat = 12

    // Motion. Reduce Motion replaces these with fades in views that animate.
    static let spring = Animation.spring(response: 0.52, dampingFraction: 0.86)
    static let snappy = Animation.spring(response: 0.3, dampingFraction: 0.8)
}

extension Color {
    init(hex: UInt32, opacity: Double = 1) {
        let red = Double((hex >> 16) & 0xFF) / 255
        let green = Double((hex >> 8) & 0xFF) / 255
        let blue = Double(hex & 0xFF) / 255
        self.init(.sRGB, red: red, green: green, blue: blue, opacity: opacity)
    }

    /// A color that resolves differently in light and dark mode.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { traits in
            UIColor(hex: traits.userInterfaceStyle == .dark ? dark : light)
        })
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        let red = CGFloat((hex >> 16) & 0xFF) / 255
        let green = CGFloat((hex >> 8) & 0xFF) / 255
        let blue = CGFloat(hex & 0xFF) / 255
        self.init(red: red, green: green, blue: blue, alpha: 1)
    }
}
