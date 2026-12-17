import Foundation

/// Curated entry points for Browse. Colors are stored as RGB hex values so
/// the model stays independent of SwiftUI.
struct Genre: Identifiable, Hashable, Sendable {
    let name: String
    let symbol: String
    let colors: [UInt32]

    var id: String { name }

    static let all: [Genre] = [
        Genre(name: "Electronic", symbol: "bolt.fill", colors: [0x5B4BFF, 0x22D3EE]),
        Genre(name: "Hip-Hop/Rap", symbol: "music.mic", colors: [0xFF7A3D, 0xE0245E]),
        Genre(name: "House", symbol: "sparkles", colors: [0x7C3AED, 0xEC4899]),
        Genre(name: "Techno", symbol: "gearshape.2.fill", colors: [0x0EA5E9, 0x1E293B]),
        Genre(name: "Dubstep", symbol: "waveform.path", colors: [0x111827, 0x8B5CF6]),
        Genre(name: "Lo-Fi", symbol: "cup.and.saucer.fill", colors: [0xF59E0B, 0xFB7185]),
        Genre(name: "Ambient", symbol: "moon.stars.fill", colors: [0x1D4ED8, 0x14B8A6]),
        Genre(name: "R&B/Soul", symbol: "heart.fill", colors: [0xBE123C, 0xF97316])
    ]

    static func named(_ name: String) -> Genre {
        if let match = all.first(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) {
            return match
        }
        return Genre(name: name, symbol: "music.note", colors: [0x6366F1, 0xEC4899])
    }
}
