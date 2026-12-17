import Foundation

/// Extension point for a future SpicyLyricsProvider.
///
/// Spicy Lyrics (https://spicylyrics.org) is a Spicetify extension for desktop
/// Spotify. It does not document a public API for third-party apps. Auralis
/// therefore does NOT call, scrape, or reverse-engineer Spicy Lyrics, its
/// private endpoints, or its assets.
///
/// Add a provider here only if Spicy Lyrics maintainers grant API access in
/// writing, or if their published terms clearly allow third-party apps to use
/// a documented public API. Until then this file contains no network code.
///
/// To add it later:
/// 1. Add a case to `LyricsProviderID` and its display metadata.
/// 2. Replace the placeholder below with a `struct` that conforms to
///    `LyricsProvider` and implements:
///        func lyrics(for track: Track) async throws -> Lyrics
/// 3. Register the provider in `LyricsService.defaultProviders()`.
/// 4. Add its license and attribution text to `LyricsCreditsView` and README.
///
/// Example (commented out on purpose):
///
///     struct SpicyLyricsProvider: LyricsProvider {
///         let id: LyricsProviderID = .spicyLyrics
///         func lyrics(for track: Track) async throws -> Lyrics {
///             // Call only the documented, permitted API.
///             // Return Lyrics with real parsed timings and full source credit.
///             throw LyricsProviderError.unavailable("No permitted API.")
///         }
///     }
enum SpicyLyricsProvider {
    static let isImplemented = false

    static let note = """
    Spicy Lyrics has no documented public API for third-party apps. Auralis does not call, scrape, or reverse-engineer Spicy Lyrics. This file is a marked extension point only; a provider will be added only if the maintainers grant access or their terms allow it.
    """

    static let homepage = URL(string: "https://spicylyrics.org")!
}

/// Unison is left out on purpose. Its terms allow use only by individuals,
/// non-profit organizations, schools, libraries, public bodies, and open-source
/// projects whose full source is public. Auralis is an app, so it does not
/// call Unison. This policy text is shown on the credits screen.
enum UnisonPolicy {
    static let homepage = URL(string: "https://unison.betterlyrics.org")!

    static let note = """
    Unison is not used by Auralis. Its terms allow API use only by individuals, non-profits, schools, libraries, public bodies, and open-source projects whose source is public. Auralis is an app, so it does not call Unison.
    """
}
