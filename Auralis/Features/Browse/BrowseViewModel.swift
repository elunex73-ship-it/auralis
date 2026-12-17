import Combine
import Foundation

@MainActor
final class BrowseViewModel: ObservableObject {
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

    static var preview: BrowseViewModel {
        let model = BrowseViewModel(autoload: false)
        model.playlists = PreviewData.playlists
        return model
    }

    func load(force: Bool = false) async {
        guard autoload, !isLoading else { return }
        if hasLoaded && !force { return }

        isLoading = true
        if force { errorMessage = nil }

        let result: CatalogPayload<[CatalogPlaylist]>? = try? await client.trendingPlaylists(
            time: .week, limit: 12
        )

        if let result, !result.value.isEmpty {
            playlists = result.value
            isShowingCachedData = result.isFromCache
            errorMessage = nil
        } else if playlists.isEmpty {
            errorMessage = "Can't reach the Audius catalog. Check your connection and try again."
        } else {
            isShowingCachedData = true
        }

        hasLoaded = true
        isLoading = false
    }
}
