import Foundation

/// An artist profile. Summaries are built from tracks and upgraded by the API.
struct Artist: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let name: String
    let handle: String?
    let avatarURLs: [URL]
    let bannerURLs: [URL]
    let bio: String?
    let followerCount: Int?
    let trackCount: Int?
    let permalink: URL?
    /// Public Spotify monthly listeners, when known (from the public kworb list).
    var monthlyListeners: Int? = nil
    /// Spotify artist ID for artists found through the public stats.fm search.
    var spotifyArtistID: String? = nil

    /// True for a popular artist result that is not an Audius account. Its page
    /// searches the Audius catalog for songs by this artist instead.
    var isPopularProfile: Bool { spotifyArtistID != nil }

    var handleLabel: String? {
        guard let handle, !handle.isEmpty else { return nil }
        return "@\(handle)"
    }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Unknown artist" : trimmed
    }
}
