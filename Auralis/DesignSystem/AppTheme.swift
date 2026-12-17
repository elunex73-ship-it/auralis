import SwiftUI

/// Color themes the listener can choose in Settings. Each theme sets the
/// accent colors, gradients and the background glow used when no artwork is
/// playing. `rose` is the original look.
enum AppTheme: String, CaseIterable, Codable, Identifiable, Sendable {
    case rose
    case ocean
    case violet
    case emerald
    case amber
    case slate

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .rose: return "Rose"
        case .ocean: return "Ocean"
        case .violet: return "Violet"
        case .emerald: return "Emerald"
        case .amber: return "Amber"
        case .slate: return "Slate"
        }
    }

    var tagline: String {
        switch self {
        case .rose: return "Warm pink and purple, the original look."
        case .ocean: return "Cool blue and teal."
        case .violet: return "Deep purple and indigo."
        case .emerald: return "Fresh green and teal."
        case .amber: return "Warm orange and gold."
        case .slate: return "Calm blue-grey and silver."
        }
    }

    // MARK: - Accent colors

    var accentLight: UInt32 {
        switch self {
        case .rose: return 0xC7244D
        case .ocean: return 0x0A6ED1
        case .violet: return 0x6D3AE0
        case .emerald: return 0x0F8A5F
        case .amber: return 0xB85C00
        case .slate: return 0x3F5878
        }
    }

    var accentDark: UInt32 {
        switch self {
        case .rose: return 0xFF8AA3
        case .ocean: return 0x6FD0FF
        case .violet: return 0xC2A6FF
        case .emerald: return 0x6EE7B0
        case .amber: return 0xFFB86B
        case .slate: return 0xA8C2E0
        }
    }

    var controlTint: UInt32 {
        switch self {
        case .rose: return 0xB81F45
        case .ocean: return 0x0B5FB0
        case .violet: return 0x5B2BC4
        case .emerald: return 0x0C7450
        case .amber: return 0x9C4D00
        case .slate: return 0x334A66
        }
    }

    var secondaryLight: UInt32 {
        switch self {
        case .rose: return 0x5236C8
        case .ocean: return 0x0F7C8C
        case .violet: return 0xA12FB8
        case .emerald: return 0x0B7A8C
        case .amber: return 0xB83A5E
        case .slate: return 0x5B6B82
        }
    }

    var secondaryDark: UInt32 {
        switch self {
        case .rose: return 0xB3A2FF
        case .ocean: return 0x5FE0E0
        case .violet: return 0xF0A6FF
        case .emerald: return 0x6FD9E8
        case .amber: return 0xFF9AB5
        case .slate: return 0xB9C7D8
        }
    }

    var gradientStart: UInt32 {
        switch self {
        case .rose: return 0xC7244D
        case .ocean: return 0x0A6ED1
        case .violet: return 0x6D3AE0
        case .emerald: return 0x0F8A5F
        case .amber: return 0xD96A00
        case .slate: return 0x3F5878
        }
    }

    var gradientEnd: UInt32 {
        switch self {
        case .rose: return 0x7C3AED
        case .ocean: return 0x0F9E8C
        case .violet: return 0xB832C7
        case .emerald: return 0x0B7A8C
        case .amber: return 0xB83A5E
        case .slate: return 0x5B6B82
        }
    }

    var heroColors: [UInt32] {
        switch self {
        case .rose: return [0x1A102E, 0x3D1B5C, 0x7A1F45]
        case .ocean: return [0x07182B, 0x0B2E4F, 0x0B5266]
        case .violet: return [0x160B2E, 0x2D185C, 0x4F1F6B]
        case .emerald: return [0x06201B, 0x0B3B32, 0x0B4E45]
        case .amber: return [0x26160A, 0x4A2710, 0x5E2E2A]
        case .slate: return [0x0D131C, 0x1C2838, 0x2B3A4D]
        }
    }

    // MARK: - Ambient background palette

    var ambientPalette: ArtworkPalette {
        switch self {
        case .rose:
            return .aurora
        case .ocean:
            return ArtworkPalette(
                primary: RGBColor(0.10, 0.36, 0.78),
                secondary: RGBColor(0.05, 0.55, 0.65),
                accent: RGBColor(0.30, 0.78, 0.95),
                deep: RGBColor(0.03, 0.08, 0.16)
            )
        case .violet:
            return ArtworkPalette(
                primary: RGBColor(0.36, 0.22, 0.78),
                secondary: RGBColor(0.55, 0.20, 0.62),
                accent: RGBColor(0.74, 0.42, 0.95),
                deep: RGBColor(0.06, 0.04, 0.15)
            )
        case .emerald:
            return ArtworkPalette(
                primary: RGBColor(0.09, 0.48, 0.34),
                secondary: RGBColor(0.05, 0.45, 0.52),
                accent: RGBColor(0.35, 0.83, 0.62),
                deep: RGBColor(0.03, 0.10, 0.09)
            )
        case .amber:
            return ArtworkPalette(
                primary: RGBColor(0.80, 0.42, 0.10),
                secondary: RGBColor(0.70, 0.24, 0.32),
                accent: RGBColor(0.97, 0.68, 0.30),
                deep: RGBColor(0.12, 0.07, 0.04)
            )
        case .slate:
            return ArtworkPalette(
                primary: RGBColor(0.24, 0.33, 0.46),
                secondary: RGBColor(0.20, 0.38, 0.48),
                accent: RGBColor(0.55, 0.68, 0.82),
                deep: RGBColor(0.05, 0.07, 0.10)
            )
        }
    }
}
