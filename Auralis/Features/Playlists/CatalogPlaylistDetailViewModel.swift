import Combine
import Foundation

@MainActor
final class CatalogPlaylistDetailViewModel: ObservableObject {
    @Published private(set) var playlist: CatalogPlaylist
    @Published private(set) var tracks: [Track] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isShowingCachedData = false
    @Published private(set) var errorMessage: String?

    private let client: AudiusClient
    private let autoload: Bool
    private var hasLoaded = false

    init(playlist: CatalogPlaylist, client: AudiusClient = .shared, autoload: Bool = true) {
        self.playlist = playlist
        self.client = client
        self.autoload = autoload
    }

    static func preview(playlist: CatalogPlaylist? = nil) -> CatalogPlaylistDetailViewModel {
        let chosen = playlist
            ?? PreviewData.playlists.first(where: \.isAlbum)
            ?? PreviewData.playlists[0]
        let model = CatalogPlaylistDetailViewModel(playlist: chosen, autoload: false)
        model.tracks = Array(PreviewData.tracks.prefix(4))
        return model
    }

    func load(force: Bool = false) async {
        guard autoload, !isLoading else { return }
        if hasLoaded && !force { return }

        isLoading = true
        if force { errorMessage = nil }

        // Read main-actor state before starting concurrent child tasks.
        let client = self.client
        let playlistID = playlist.id

        async let detailResult: CatalogPayload<CatalogPlaylist>? = try? await client.playlist(id: playlistID)
        async let tracksResult: CatalogPayload<[Track]>? = try? await client.playlistTracks(
            id: playlistID, limit: 100
        )

        let detail = await detailResult
        let trackPayload = await tracksResult

        if let detail {
            playlist = detail.value
        }
        if let trackPayload {
            tracks = trackPayload.value
        }

        let cachedFlags = [detail?.isFromCache, trackPayload?.isFromCache].compactMap { $0 }

        if detail == nil && trackPayload == nil && tracks.isEmpty {
            errorMessage = "Can't reach the Audius catalog. Check your connection and try again."
        } else {
            isShowingCachedData = cachedFlags.contains(true)
            errorMessage = nil
        }

        hasLoaded = true
        isLoading = false
    }
}
