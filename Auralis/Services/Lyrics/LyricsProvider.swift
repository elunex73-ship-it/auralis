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
    case bini
    case netease
    case kugou
    case qqmusic

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .lrclib: return "LRCLIB"
        case .amll: return "AMLL TTML DB"
        case .lrcmux: return "lrcmux"
        case .bini: return "BiniLyrics"
        case .netease: return "NetEase Cloud Music"
        case .kugou: return "KuGou"
        case .qqmusic: return "QQ Music"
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
        case .bini:
            return "TTML lyrics from the lrc.red catalogue with word or line timing, matched within 4 seconds of the song length."
        case .netease:
            return "NetEase Cloud Music word timing, with line timing as a fallback. Good for songs the other sources only time by line."
        case .kugou:
            return "KuGou word-timed KRC lyrics for Mandarin, Cantonese and other Asian songs."
        case .qqmusic:
            return "QQ Music line-timed lyrics for Mandarin, Cantonese and other Asian songs."
        }
    }

    var qualityBadge: String {
        switch self {
        case .lrclib: return "Word + line"
        case .amll: return "Word"
        case .lrcmux: return "Word + line"
        case .bini: return "Word + line"
        case .netease: return "Word + line"
        case .kugou: return "Word"
        case .qqmusic: return "Line"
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
        case .bini:
            return URL(string: "https://lrc.red")!
        case .netease:
            return URL(string: "https://music.163.com")!
        case .kugou:
            return URL(string: "https://www.kugou.com")!
        case .qqmusic:
            return URL(string: "https://y.qq.com")!
        }
    }

    /// Order used on a fresh install and to fill gaps in a saved order.
    /// The four sources below lrcmux are the ones the reference Spotify mod uses;
    /// they run after the open databases so word-synced open results still win.
    static let defaultOrder: [LyricsProviderID] = [
        .lrclib, .amll, .lrcmux, .bini, .netease, .kugou, .qqmusic
    ]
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
