import Foundation

/// The lyric sources Auralis can ask. Adding a new provider means adding a
/// case here and registering a `LyricsProvider` with `LyricsService`.
///
/// Unison is intentionally not a case: its license allows only individuals,
/// non-profits and open-source projects, not any app. See README.
/// Spicy Lyrics is intentionally not a case: it has no documented public API
/// for third-party apps. See `SpicyLyricsProvider.swift`.
enum LyricsProviderID: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case lrclib
    case amll
    case lrcmux

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lrclib: return "LRCLIB"
        case .amll: return "AMLL TTML DB"
        case .lrcmux: return "lrcmux"
        }
    }

    var summary: String {
        switch self {
        case .lrclib:
            return "Community word- and line-synced lyrics. Matched by artist, title and duration."
        case .amll:
            return "Community TTML lyrics with word timing and background vocals. Searched by title and artist."
        case .lrcmux:
            return "Open lyric aggregator with word and line timing from Deezer, KuGou and YouTube Music."
        }
    }

    var qualityBadge: String {
        switch self {
        case .lrclib: return "Word + line"
        case .amll: return "Word"
        case .lrcmux: return "Word + line"
        }
    }

    var homepage: URL {
        switch self {
        case .lrclib:
            return URL(string: "https://lrclib.net")!
        case .amll:
            return URL(string: "https://github.com/amll-dev/amll-ttml-db")!
        case .lrcmux:
            return URL(string: "https://lrcmux.dev")!
        }
    }

    /// Order used on a fresh install and to fill gaps in a saved order.
    static let defaultOrder: [LyricsProviderID] = [.lrclib, .amll, .lrcmux]
}

/// Contract for every lyric source. Providers receive only the track's title,
/// artist, duration and (when available) album. They never receive a track ID,
/// user ID, or any other identifier.
protocol LyricsProvider: Sendable {
    var id: LyricsProviderID { get }
    func lyrics(for track: Track) async throws -> Lyrics
}

enum LyricsProviderError: Error, Sendable, Equatable {
    case notFound
    case offline
    case rateLimited(retryAfter: TimeInterval?)
    case http(status: Int)
    case invalidResponse
    case decoding
    case network
    case unavailable(String)

    var isNotFound: Bool {
        if case .notFound = self { return true }
        return false
    }
}
