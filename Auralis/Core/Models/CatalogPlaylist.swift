import Foundation

/// A playlist or album hosted on Audius. Audius stores albums as playlists
/// with `is_album` set, so both share one model and one detail screen.
struct CatalogPlaylist: Identifiable, Codable, Hashable, Sendable {
    let id: String
    let name: String
    let ownerID: String
    let ownerName: String
    let ownerHandle: String?
    let ownerAvatarURLs: [URL]
    let artworkURLs: [URL]
    let trackCount: Int
    let isAlbum: Bool
    let description: String
    let permalink: URL?

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled \(kindLabel.lowercased())" : trimmed
    }

    var kindLabel: String { isAlbum ? "Album" : "Playlist" }

    var owner: Artist {
        Artist(
            id: ownerID,
            name: ownerName,
            handle: ownerHandle,
            avatarURLs: ownerAvatarURLs,
            bannerURLs: [],
            bio: nil,
            followerCount: nil,
            trackCount: nil,
            permalink: nil
        )
    }
}
