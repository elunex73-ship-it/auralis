import Foundation

/// A playlist made by the listener on this device.
struct UserPlaylist: Identifiable, Codable, Hashable, Sendable {
    let id: UUID
    var name: String
    var notes: String?
    let createdAt: Date
    var updatedAt: Date
    var tracks: [Track]

    init(
        id: UUID = UUID(),
        name: String,
        notes: String? = nil,
        createdAt: Date = Date(),
        updatedAt: Date = Date(),
        tracks: [Track] = []
    ) {
        self.id = id
        self.name = name
        self.notes = notes
        self.createdAt = createdAt
        self.updatedAt = updatedAt
        self.tracks = tracks
    }

    var totalDuration: TimeInterval {
        tracks.reduce(0) { $0 + $1.duration }
    }

    var displayName: String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? "Untitled Playlist" : trimmed
    }
}
