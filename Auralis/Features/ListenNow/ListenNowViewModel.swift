import Combine
import Foundation

@MainActor
final class ListenNowViewModel: ObservableObject {
    @Published private(set) var shelves: [DiscoverShelf] = []
    @Published private(set) var playlists: [CatalogPlaylist] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isShowingCachedData = false
    @Published private(set) var errorMessage: String?

    private let client: AudiusClient
    private let autoload: Bool
    private var hasLoaded = false

    init(client: AudiusClient = .shared, autoload: Bool = true) {
        self.client = client
        self.autoload = autoload
    }

    static var preview: ListenNowViewModel {
        let model = ListenNowViewModel(autoload: false)
        model.shelves = PreviewData.shelves
        model.playlists = PreviewData.playlists
        return model
    }

    static var previewLoading: ListenNowViewModel {
        let model = ListenNowViewModel(autoload: false)
        model.isLoading = true
        return model
    }

    func load(force: Bool = false) async {
        guard autoload, !isLoading else { return }
        if hasLoaded && !force { return }

        isLoading = true
        if force { errorMessage = nil }

        // Copy the actor-isolated client into a local constant so the
        // concurrent child tasks never touch main-actor state directly.
        let client = self.client

        // The three requests run in parallel. A failure in one shelf should
        // not hide the other shelves.
        async let weekResult: CatalogPayload<[Track]>? = try? await client.trendingTracks(
            time: .week, limit: 20
        )
        async let allTimeResult: CatalogPayload<[Track]>? = try? await client.trendingTracks(
            time: .allTime, limit: 20
        )
        async let playlistsResult: CatalogPayload<[CatalogPlaylist]>? = try? await client.trendingPlaylists(
            time: .week, limit: 12
        )

        let week = await weekResult
        let allTime = await allTimeResult
        let playlistPayload = await playlistsResult

        var newShelves: [DiscoverShelf] = []
        if let week, !week.value.isEmpty {
            newShelves.append(
                DiscoverShelf(
                    id: "trending",
                    title: "Trending this week",
                    subtitle: "The most played tracks on Audius right now.",
                    tracks: week.value
                )
            )
        }
        if let allTime, !allTime.value.isEmpty {
            newShelves.append(
                DiscoverShelf(
                    id: "all-time",
                    title: "All-time favorites",
                    subtitle: "The tracks that stayed on top.",
                    tracks: allTime.value
                )
            )
        }

        let newPlaylists = playlistPayload?.value ?? []
        let cachedFlags = [week?.isFromCache, allTime?.isFromCache, playlistPayload?.isFromCache].compactMap { $0 }

        if newShelves.isEmpty && newPlaylists.isEmpty {
            if shelves.isEmpty && playlists.isEmpty {
                errorMessage = "Can't reach the Audius catalog. Check your connection and try again."
            } else {
                // Keep what is already on screen and flag it as saved data.
                isShowingCachedData = true
            }
        } else {
            shelves = newShelves
            playlists = newPlaylists
            isShowingCachedData = cachedFlags.contains(true)
            errorMessage = nil
        }

        hasLoaded = true
        isLoading = false
    }
}
