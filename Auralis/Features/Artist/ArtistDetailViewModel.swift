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
            artist = profile.value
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
}
