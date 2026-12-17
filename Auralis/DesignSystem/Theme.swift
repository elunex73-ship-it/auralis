import SwiftUI
import UIKit

/// Shared tokens for spacing, type, and color. All fonts use system text
/// styles so Dynamic Type works without extra work in each view.
enum Theme {
    // Selected color theme. Kept behind a small lock so the computed colors
    // below can be read from any context; `ThemeStore` writes it and refreshes
    // the UI when the listener picks a new theme in Settings.
    private final class ThemeBox: @unchecked Sendable {
        private let lock = NSLock()
        private var value: AppTheme = .rose

        func get() -> AppTheme {
            lock.lock()
            defer { lock.unlock() }
            return value
        }

        func set(_ theme: AppTheme) {
            lock.lock()
            value = theme
            lock.unlock()
        }
    }

    private static let themeBox = ThemeBox()

    static var appTheme: AppTheme {
        get { themeBox.get() }
        set { themeBox.set(newValue) }
    }

    // Brand colors. `accent` is used for tinting icons and text and is adjusted
    // for both appearances; `controlTint` is darker so white glyphs on a
    // tinted control keep strong contrast. All follow the selected theme.
    static var accent: Color {
        Color(light: appTheme.accentLight, dark: appTheme.accentDark)
    }
    static var controlTint: Color { Color(hex: appTheme.controlTint) }
    static var accentSecondary: Color {
        Color(light: appTheme.secondaryLight, dark: appTheme.secondaryDark)
    }

    static let pagePadding: CGFloat = 20
    static let sectionSpacing: CGFloat = 28
    static let cardCornerRadius: CGFloat = 26
    static let artworkCornerRadius: CGFloat = 22

    static let opaqueSurface = Color(light: 0xF7F4F8, dark: 0x1B1820)
    static var opaqueBorder: Color { Color.primary.opacity(0.14) }
    static let groupedBackground = Color(uiColor: .systemGroupedBackground)

    static var heroGradient: LinearGradient {
        LinearGradient(
            colors: appTheme.heroColors.map { Color(hex: $0) },
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static var accentGradient: LinearGradient {
        LinearGradient(
            colors: [Color(hex: appTheme.gradientStart), Color(hex: appTheme.gradientEnd)],
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    /// Background palette used when no artwork is playing and behind sheets.
    static var ambientPalette: ArtworkPalette { appTheme.ambientPalette }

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
