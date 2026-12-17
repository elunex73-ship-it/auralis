import Combine
import Foundation

@MainActor
final class GenreDetailViewModel: ObservableObject {
    let genre: Genre

    @Published private(set) var tracks: [Track] = []
    @Published private(set) var isLoading = false
    @Published private(set) var isShowingCachedData = false
    @Published private(set) var errorMessage: String?

    private let client: AudiusClient
    private let autoload: Bool
    private var hasLoaded = false

    init(genre: Genre, client: AudiusClient = .shared, autoload: Bool = true) {
        self.genre = genre
        self.client = client
        self.autoload = autoload
    }

    static func preview(for genre: Genre = Genre.all[0]) -> GenreDetailViewModel {
        let model = GenreDetailViewModel(genre: genre, autoload: false)
        model.tracks = PreviewData.tracks
        return model
    }

    func load(force: Bool = false) async {
        guard autoload, !isLoading else { return }
        if hasLoaded && !force { return }

        isLoading = true
        if force { errorMessage = nil }

        var result: CatalogPayload<[Track]>? = try? await client.trendingTracks(
            time: .week, genre: genre.name, limit: 40
        )

        // Rare genres can have no trending results. Search gives them a shelf.
        if result == nil || (result?.value.isEmpty ?? true) {
            result = try? await client.searchTracks(query: genre.name, limit: 35)
        }

        if let result, !result.value.isEmpty {
            tracks = result.value
            isShowingCachedData = result.isFromCache
            errorMessage = nil
        } else if tracks.isEmpty {
            errorMessage = "Can't reach the Audius catalog. Check your connection and try again."
        } else {
            isShowingCachedData = true
        }

        hasLoaded = true
        isLoading = false
    }
}
