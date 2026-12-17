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

    var handleLabel: String? {
        guard let handle, !handle.isEmpty else { return nil }
        return "@\(handle)"
    }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Unknown artist" : trimmed
    }
}
