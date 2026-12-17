import Combine
import Foundation

/// Drives "Import from Spotify": remembers the listener's Spotify Client ID,
/// runs the PKCE sign-in, lists playlists, and imports the chosen playlists,
/// Liked Songs and followed artists into the local library after matching
/// each song against the Audius catalog.
@MainActor
final class SpotifyImportStore: ObservableObject {
    @Published var clientID: String
    @Published private(set) var isSignedIn = false
    @Published private(set) var accountName: String?
    @Published private(set) var playlists: [SpotifyPlaylistSummary] = []
    @Published var selectedPlaylistIDs: Set<String> = []
    @Published var includeLikedSongs = false
    @Published var includeFollowedArtists = false
    @Published private(set) var isBusy = false
    @Published private(set) var statusMessage: String?
    @Published private(set) var errorMessage: String?
    @Published private(set) var summaryMessage: String?

    private var client: SpotifyClient?
    private let fileURL: URL?
    private let audius: AudiusClient

    private struct SavedConfig: Codable, Sendable {
        var clientID: String = ""
    }

    init(fileURL: URL? = Persistence.spotifyImportURL(), audius: AudiusClient = .shared) {
        self.fileURL = fileURL
        self.audius = audius
        self.clientID = ""
        loadConfig()
    }

    var trimmedClientID: String {
        clientID.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    var selectedCount: Int {
        playlists.filter { selectedPlaylistIDs.contains($0.id) }.count
            + (includeLikedSongs ? 1 : 0)
            + (includeFollowedArtists ? 1 : 0)
    }

    // MARK: - Sign in

    func signIn() async {
        let id = trimmedClientID
        guard !id.isEmpty else {
            errorMessage = SpotifyImportError.missingClientID.errorDescription
            return
        }
        clientID = id
        saveConfig()
        errorMessage = nil
        summaryMessage = nil
        isBusy = true
        statusMessage = "Opening Spotify sign-in…"
        defer {
            isBusy = false
            statusMessage = nil
        }

        do {
            let auth = SpotifyAuthSession()
            let result = try await auth.requestCode(clientID: id)
            statusMessage = "Connecting to your Spotify library…"
            let client = try await SpotifyClient.authorized(
                clientID: id,
                code: result.code,
                verifier: result.verifier
            )
            let profile = try await client.profile()
            let lists = try await client.playlists()
            self.client = client
            self.accountName = profile.displayName
            self.playlists = lists
            self.selectedPlaylistIDs = Set(lists.map(\.id))
            self.isSignedIn = true
        } catch {
            errorMessage = message(for: error)
        }
    }

    func signOut() {
        client = nil
        isSignedIn = false
        accountName = nil
        playlists = []
        selectedPlaylistIDs = []
        includeLikedSongs = false
        includeFollowedArtists = false
        errorMessage = nil
        summaryMessage = nil
        statusMessage = nil
    }

    func togglePlaylist(_ id: String) {
        if selectedPlaylistIDs.contains(id) {
            selectedPlaylistIDs.remove(id)
        } else {
            selectedPlaylistIDs.insert(id)
        }
    }

    func selectAllPlaylists() {
        selectedPlaylistIDs = Set(playlists.map(\.id))
    }

    func clearPlaylists() {
        selectedPlaylistIDs = []
    }

    // MARK: - Import

    func importSelected(into library: LibraryStore) async {
        guard let client else {
            errorMessage = SpotifyImportError.notSignedIn.errorDescription
            return
        }
        let chosen = playlists.filter { selectedPlaylistIDs.contains($0.id) }
        guard !chosen.isEmpty || includeLikedSongs || includeFollowedArtists else {
            errorMessage = "Choose at least one playlist, Liked Songs or followed artists."
            return
        }

        errorMessage = nil
        summaryMessage = nil
        isBusy = true
        statusMessage = "Starting import…"
        defer {
            isBusy = false
            statusMessage = nil
        }

        var playlistsAdded = 0
        var playlistSongsAdded = 0
        var favoritesAdded = 0
        var songsUnmatched = 0
        var artistsAdded = 0
        var failures: [String] = []

        for (index, playlist) in chosen.enumerated() {
            statusMessage = "Reading “\(playlist.name)” (\(index + 1) of \(chosen.count))…"
            do {
                let spotifySongs = try await client.playlistSongs(id: playlist.id)
                statusMessage = "Matching songs from “\(playlist.name)”…"
                let matched = await match(spotifySongs: spotifySongs) { [weak self] done, total in
                    self?.statusMessage = "Matching “\(playlist.name)” · \(done) of \(total)…"
                }
                songsUnmatched += matched.unmatched
                if !matched.tracks.isEmpty {
                    library.importPlaylist(
                        name: playlist.name,
                        notes: "Imported from Spotify.",
                        tracks: matched.tracks
                    )
                    playlistsAdded += 1
                    playlistSongsAdded += matched.tracks.count
                }
            } catch {
                failures.append("“\(playlist.name)”: \(message(for: error))")
            }
        }

        if includeLikedSongs {
            statusMessage = "Reading your Liked Songs…"
            do {
                let spotifySongs = try await client.likedSongs()
                statusMessage = "Matching your Liked Songs…"
                let matched = await match(spotifySongs: spotifySongs) { [weak self] done, total in
                    self?.statusMessage = "Matching Liked Songs · \(done) of \(total)…"
                }
                songsUnmatched += matched.unmatched
                for track in matched.tracks where library.addFavorite(track) {
                    favoritesAdded += 1
                }
            } catch {
                failures.append("Liked Songs: \(message(for: error))")
            }
        }

        if includeFollowedArtists {
            statusMessage = "Reading the artists you follow…"
            do {
                let artists = try await client.followedArtists()
                for (index, artist) in artists.enumerated() {
                    statusMessage = "Matching artists · \(index + 1) of \(artists.count)…"
                    let response = try? await audius.searchArtists(query: artist.name, limit: 3)
                    if let candidates = response?.value,
                       let match = candidates.first(where: {
                           SpotifyTrackMatcher.artistSimilarity(songArtists: [artist.name], trackArtist: $0.name) >= 1
                       }) ?? candidates.first {
                        if library.addFollowedArtist(match) {
                            artistsAdded += 1
                        }
                    }
                }
            } catch {
                failures.append("Followed artists: \(message(for: error))")
            }
        }

        var parts: [String] = []
        if playlistsAdded > 0 {
            let songLabel = playlistSongsAdded == 1 ? "song" : "songs"
            let listLabel = playlistsAdded == 1 ? "playlist" : "playlists"
            parts.append("Added \(playlistSongsAdded) \(songLabel) to \(playlistsAdded) new \(listLabel)")
        }
        if favoritesAdded > 0 {
            let label = favoritesAdded == 1 ? "song" : "songs"
            parts.append("Added \(favoritesAdded) \(label) to Favorites")
        }
        if artistsAdded > 0 {
            let label = artistsAdded == 1 ? "artist" : "artists"
            parts.append("Followed \(artistsAdded) \(label) on Audius")
        }
        var summary = parts.isEmpty ? "Nothing new was added." : parts.joined(separator: ". ") + "."
        if songsUnmatched > 0 {
            summary += songsUnmatched == 1
                ? " 1 song was not found on Audius."
                : " \(songsUnmatched) songs were not found on Audius."
        }
        if failures.isEmpty {
            summaryMessage = summary
        } else {
            errorMessage = "\(summary) \(failures.first ?? "")"
        }
    }

    // MARK: - Matching

    private func match(
        spotifySongs: [SpotifySong],
        progress: @escaping @MainActor (Int, Int) -> Void
    ) async -> (tracks: [Track], unmatched: Int) {
        var unique: [SpotifySong] = []
        var seenSpotifyIDs = Set<String>()
        for song in spotifySongs where seenSpotifyIDs.insert(song.id).inserted {
            unique.append(song)
        }

        var tracks: [Track] = []
        var seenTracks = Set<String>()
        var unmatched = 0
        for (index, song) in unique.enumerated() {
            progress(index + 1, unique.count)
            let response = try? await audius.searchTracks(query: song.searchQuery, limit: 6)
            if let candidates = response?.value,
               let matched = SpotifyTrackMatcher.bestMatch(for: song, in: candidates) {
                if seenTracks.insert(matched.id).inserted {
                    tracks.append(matched)
                }
            } else {
                unmatched += 1
            }
        }
        return (tracks, unmatched)
    }

    // MARK: - Config

    private func loadConfig() {
        guard let fileURL,
              let data = try? Data(contentsOf: fileURL),
              let saved = try? JSONDecoder().decode(SavedConfig.self, from: data)
        else { return }
        clientID = saved.clientID
    }

    private func saveConfig() {
        guard let fileURL else { return }
        let saved = SavedConfig(clientID: clientID)
        guard let data = try? JSONEncoder().encode(saved) else { return }
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: fileURL, options: [.atomic])
    }

    private func message(for error: Error) -> String {
        if let spotify = error as? SpotifyImportError,
           let description = spotify.errorDescription {
            return description
        }
        return error.localizedDescription
    }
}
