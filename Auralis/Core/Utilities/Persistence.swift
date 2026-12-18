import Foundation

/// Locations for the two small JSON files Auralis keeps on device.
enum Persistence {
    static var applicationSupportDirectory: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return base.appendingPathComponent("Auralis", isDirectory: true)
    }

    static func libraryURL() -> URL {
        applicationSupportDirectory.appendingPathComponent("library.json", isDirectory: false)
    }

    static func playerStateURL() -> URL {
        applicationSupportDirectory.appendingPathComponent("player-state.json", isDirectory: false)
    }

    static func lyricsSettingsURL() -> URL {
        applicationSupportDirectory.appendingPathComponent("lyrics-settings.json", isDirectory: false)
    }

    /// Stores only the listener's Spotify Client ID (not a secret under PKCE).
    static func spotifyImportURL() -> URL {
        applicationSupportDirectory.appendingPathComponent("spotify-import.json", isDirectory: false)
    }

    /// Selected color theme (`theme.json` in Application Support).
    static func themeURL() -> URL {
        applicationSupportDirectory.appendingPathComponent("theme.json", isDirectory: false)
    }

    static var cachesDirectory: URL {
        let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first
            ?? URL(fileURLWithPath: NSTemporaryDirectory(), isDirectory: true)
        return base.appendingPathComponent("Auralis", isDirectory: true)
    }

    /// Cached artist search rankings (24-hour lifetime).
    static func artistRankingCacheDirectory() -> URL {
        cachesDirectory.appendingPathComponent("ArtistRanking", isDirectory: true)
    }
}
