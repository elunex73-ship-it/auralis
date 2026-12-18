import Combine
import Foundation

@MainActor
final class ArtistDetailViewModel: ObservableObject {
    @Published private(set) var artist: Artist
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var albums: [CatalogPlaylist] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isShowingCachedData = false
    @Published private(set) var errorMessage: String?

    private let client: AudiusClient
    private let autoload: Bool
    private var hasLoaded = false

    init(artist: Artist, client: AudiusClient = .shared, autoload: Bool = true) {
        self.artist = artist
        self.client = client
        self.autoload = autoload
    }

    static func preview(artist: Artist = PreviewData.artist) -> ArtistDetailViewModel {
        let model = ArtistDetailViewModel(artist: artist, autoload: false)
        model.tracks = Array(PreviewData.tracks.prefix(5))
        model.albums = PreviewData.playlists.filter(\.isAlbum)
        return model
    }

    func load(force: Bool = false) async {
        guard autoload, !isLoading else { return }
        if hasLoaded && !force { return }

        isLoading = true
        if force { errorMessage = nil }

        // Ranked artists from MusicBrainz that are not Audius accounts: find
        // their songs by matching the Audius catalog against the name.
        if artist.isExternalProfile {
            await loadExternalArtist(force: force)
            return
        }

        // Read main-actor state before starting concurrent child tasks.
        let client = self.client
        let artistID = artist.id

        async let profileResult: CatalogPayload<Artist>? = try? await client.artist(id: artistID)
        async let tracksResult: CatalogPayload<[Track]>? = try? await client.artistTracks(
            id: artistID, limit: 25
        )
        async let albumsResult: CatalogPayload<[CatalogPlaylist]>? = try? await client.artistAlbums(
            id: artistID, limit: 12
        )

        let profile = await profileResult
        let trackPayload = await tracksResult
        let albumsPayload = await albumsResult

        if let profile {
            artist = Self.merge(profile: profile.value, ranking: artist)
        }
        if let trackPayload {
            tracks = trackPayload.value
        }
        if let albumsPayload {
            albums = albumsPayload.value
        }

        let cachedFlags = [
            profile?.isFromCache,
            trackPayload?.isFromCache,
            albumsPayload?.isFromCache
        ].compactMap { $0 }

        if profile == nil && trackPayload == nil && albumsPayload == nil && tracks.isEmpty {
            errorMessage = "Can't reach the Audius catalog. Check your connection and try again."
        } else {
            isShowingCachedData = cachedFlags.contains(true)
            errorMessage = nil
        }

        hasLoaded = true
        isLoading = false
    }

    /// Keeps the MusicBrainz ranking details when the Audius profile loads,
    /// because the API profile has no MusicBrainz fields.
    private static func merge(profile: Artist, ranking: Artist) -> Artist {
        Artist(
            id: profile.id,
            name: profile.name,
            handle: profile.handle,
            avatarURLs: profile.avatarURLs,
            bannerURLs: profile.bannerURLs,
            bio: profile.bio,
            followerCount: profile.followerCount,
            trackCount: profile.trackCount,
            permalink: profile.permalink,
            musicBrainzID: ranking.musicBrainzID,
            disambiguation: ranking.disambiguation,
            country: ranking.country,
            lifeSpan: ranking.lifeSpan,
            genres: ranking.genres,
            isExternal: false
        )
    }

    private func loadExternalArtist(force: Bool) async {
        let client = self.client
        let name = artist.displayName
        async let tracksResult: CatalogPayload<[Track]>? = try? await client.searchTracks(
            query: name, limit: 25
        )
        let payload = await tracksResult

        guard !Task.isCancelled else {
            isLoading = false
            return
        }

        if let payload {
            let value = payload.value
            let strict = value.filter { track in
                SpotifyTrackMatcher.artistSimilarity(
                    songArtists: [track.artistName],
                    trackArtist: name
                ) >= 1
            }
            let lenient = value.filter { track in
                SpotifyTrackMatcher.artistSimilarity(
                    songArtists: [track.artistName],
                    trackArtist: name
                ) >= 0.6
            }
            tracks = strict.isEmpty ? lenient : strict
            albums = []
            isShowingCachedData = payload.isFromCache
            errorMessage = nil
        } else if tracks.isEmpty {
            if force {
                errorMessage = "Can't reach the Audius catalog. Check your connection and try again."
            }
        }

        hasLoaded = true
        isLoading = false
    }
}
