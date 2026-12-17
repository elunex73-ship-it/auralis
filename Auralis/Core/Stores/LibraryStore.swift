import Combine
import Foundation

/// Listener-owned data: favorites, playlists, history, followed artists, and
/// recent searches. Everything is stored in one small JSON file on device.
@MainActor
final class LibraryStore: ObservableObject {
    @Published private(set) var favoriteTracks: [Track] = []
    @Published private(set) var playlists: [UserPlaylist] = []
    @Published private(set) var recentlyPlayed: [Track] = []
    @Published private(set) var followedArtists: [Artist] = []
    @Published private(set) var recentSearches: [String] = []

    private let fileURL: URL?

    private struct Snapshot: Codable, Sendable {
        var favoriteTracks: [Track] = []
        var playlists: [UserPlaylist] = []
        var recentlyPlayed: [Track] = []
        var followedArtists: [Artist] = []
        var recentSearches: [String] = []
    }

    private enum LoadResult: Sendable {
        case missing
        case failed
        case decoded(Snapshot)
    }

    init(fileURL: URL? = Persistence.libraryURL(), loadImmediately: Bool = true) {
        self.fileURL = fileURL
        if loadImmediately {
            load()
        }
    }

    /// Reads the saved library off the main actor. Returns a friendly message
    /// when the file exists but cannot be decoded.
    func loadFromDisk() async -> String? {
        guard let fileURL = fileURL else { return nil }
        let result = await Task.detached(priority: .userInitiated) { () -> LoadResult in
            guard let data = try? Data(contentsOf: fileURL) else { return .missing }
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            do {
                return .decoded(try decoder.decode(Snapshot.self, from: data))
            } catch {
                return .failed
            }
        }.value

        switch result {
        case .missing:
            return nil
        case .failed:
            return "Couldn't load your library. Starting fresh…"
        case .decoded(let snapshot):
            apply(snapshot)
            return nil
        }
    }

    // MARK: - Favorites

    func isFavorite(_ trackID: String) -> Bool {
        favoriteTracks.contains { $0.id == trackID }
    }

    @discardableResult
    func toggleFavorite(_ track: Track) -> Bool {
        if let index = favoriteTracks.firstIndex(where: { $0.id == track.id }) {
            favoriteTracks.remove(at: index)
            save()
            return false
        }
        favoriteTracks.insert(track, at: 0)
        save()
        return true
    }

    // MARK: - History

    func recordRecent(_ track: Track) {
        guard recentlyPlayed.first?.id != track.id else { return }
        recentlyPlayed.removeAll { $0.id == track.id }
        recentlyPlayed.insert(track, at: 0)
        if recentlyPlayed.count > 30 {
            recentlyPlayed = Array(recentlyPlayed.prefix(30))
        }
        save()
    }

    // MARK: - Playlists

    var playlistsByRecentUpdate: [UserPlaylist] {
        playlists.sorted { $0.updatedAt > $1.updatedAt }
    }

    func playlist(withID id: UUID) -> UserPlaylist? {
        playlists.first { $0.id == id }
    }

    @discardableResult
    func createPlaylist(name: String, notes: String? = nil) -> UserPlaylist? {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return nil }
        let note = notes?.trimmingCharacters(in: .whitespacesAndNewlines)
        let playlist = UserPlaylist(name: trimmed, notes: (note?.isEmpty ?? true) ? nil : note)
        playlists.insert(playlist, at: 0)
        save()
        return playlist
    }

    func deletePlaylist(id: UUID) {
        playlists.removeAll { $0.id == id }
        save()
    }

    /// Adds a playlist with its matched songs (used by Spotify import).
    @discardableResult
    func importPlaylist(name: String, notes: String? = nil, tracks: [Track]) -> UserPlaylist {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        let playlist = UserPlaylist(
            name: trimmed.isEmpty ? "Imported Playlist" : trimmed,
            notes: notes,
            tracks: tracks
        )
        playlists.insert(playlist, at: 0)
        save()
        return playlist
    }

    /// Adds a favorite when it is missing. Returns true when it was added.
    @discardableResult
    func addFavorite(_ track: Track) -> Bool {
        guard !isFavorite(track.id) else { return false }
        favoriteTracks.insert(track, at: 0)
        save()
        return true
    }

    @discardableResult
    func renamePlaylist(id: UUID, name: String, notes: String? = nil) -> Bool {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty, let index = playlists.firstIndex(where: { $0.id == id }) else {
            return false
        }
        playlists[index].name = trimmed
        if let notes {
            let trimmedNotes = notes.trimmingCharacters(in: .whitespacesAndNewlines)
            playlists[index].notes = trimmedNotes.isEmpty ? nil : trimmedNotes
        }
        playlists[index].updatedAt = Date()
        save()
        return true
    }

    func contains(trackID: String, in playlistID: UUID) -> Bool {
        playlist(withID: playlistID)?.tracks.contains { $0.id == trackID } ?? false
    }

    @discardableResult
    func add(_ track: Track, to playlistID: UUID) -> Bool {
        guard let index = playlists.firstIndex(where: { $0.id == playlistID }) else { return false }
        guard !playlists[index].tracks.contains(where: { $0.id == track.id }) else { return false }
        playlists[index].tracks.append(track)
        playlists[index].updatedAt = Date()
        save()
        return true
    }

    @discardableResult
    func remove(trackID: String, from playlistID: UUID) -> Bool {
        guard let index = playlists.firstIndex(where: { $0.id == playlistID }) else { return false }
        let before = playlists[index].tracks.count
        playlists[index].tracks.removeAll { $0.id == trackID }
        guard playlists[index].tracks.count != before else { return false }
        playlists[index].updatedAt = Date()
        save()
        return true
    }

    /// Adds the track if it is missing, removes it if it is present.
    /// Returns true when the track is in the playlist after the call.
    @discardableResult
    func toggle(_ track: Track, in playlistID: UUID) -> Bool {
        if contains(trackID: track.id, in: playlistID) {
            remove(trackID: track.id, from: playlistID)
            return false
        }
        add(track, to: playlistID)
        return true
    }

    // MARK: - Followed artists

    func isFollowing(_ artistID: String) -> Bool {
        followedArtists.contains { $0.id == artistID }
    }

    @discardableResult
    func toggleFollow(_ artist: Artist) -> Bool {
        if let index = followedArtists.firstIndex(where: { $0.id == artist.id }) {
            followedArtists.remove(at: index)
            save()
            return false
        }
        followedArtists.insert(artist, at: 0)
        save()
        return true
    }

    /// Adds a followed artist when it is missing. Returns true when it was added.
    @discardableResult
    func addFollowedArtist(_ artist: Artist) -> Bool {
        guard !isFollowing(artist.id) else { return false }
        followedArtists.insert(artist, at: 0)
        save()
        return true
    }

    // MARK: - Recent searches

    func recordSearch(_ term: String) {
        let trimmed = term.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        recentSearches.removeAll { $0.caseInsensitiveCompare(trimmed) == .orderedSame }
        recentSearches.insert(trimmed, at: 0)
        if recentSearches.count > 8 {
            recentSearches = Array(recentSearches.prefix(8))
        }
        save()
    }

    func clearRecentSearches() {
        guard !recentSearches.isEmpty else { return }
        recentSearches.removeAll()
        save()
    }

    // MARK: - Persistence

    private func load() {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let snapshot = try? decoder.decode(Snapshot.self, from: data) else { return }
        apply(snapshot)
    }

    private func apply(_ snapshot: Snapshot) {
        favoriteTracks = snapshot.favoriteTracks
        playlists = snapshot.playlists
        recentlyPlayed = snapshot.recentlyPlayed
        followedArtists = snapshot.followedArtists
        recentSearches = snapshot.recentSearches
    }

    private func save() {
        guard let fileURL else { return }
        let snapshot = Snapshot(
            favoriteTracks: favoriteTracks,
            playlists: playlists,
            recentlyPlayed: recentlyPlayed,
            followedArtists: followedArtists,
            recentSearches: recentSearches
        )
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        guard let data = try? encoder.encode(snapshot) else { return }
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: fileURL, options: [.atomic])
    }
}
