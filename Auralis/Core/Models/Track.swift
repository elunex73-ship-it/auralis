import Foundation

/// A playable song from the Audius catalog.
struct Track: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let title: String
    let artistID: String
    let artistName: String
    let artistHandle: String?
    let artistAvatarURLs: [URL]
    let artworkURLs: [URL]
    let duration: TimeInterval
    let genre: String?
    let permalink: URL?
    let streamURL: URL

    var displayTitle: String {
        let trimmed = title.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled" : trimmed
    }

    var artistSummary: Artist {
        Artist(
            id: artistID,
            name: artistName,
            handle: artistHandle,
            avatarURLs: artistAvatarURLs,
            bannerURLs: [],
            bio: nil,
            followerCount: nil,
            trackCount: nil,
            permalink: nil
        )
    }
}
