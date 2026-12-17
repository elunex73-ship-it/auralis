import Combine
import Foundation

@MainActor
final class SearchViewModel: ObservableObject {
    @Published var query: String = ""
    @Published private(set) var results: SearchResults?
    @Published private(set) var isSearching = false
    @Published private(set) var isShowingCachedData = false
    @Published private(set) var errorMessage: String?
    /// The last term that completed successfully. The view records it in
    /// recent searches.
    @Published private(set) var completedQuery: String?

    private let client: AudiusClient
    private let autoload: Bool

    init(client: AudiusClient = .shared, autoload: Bool = true) {
        self.client = client
        self.autoload = autoload
    }

    static var preview: SearchViewModel {
        let model = SearchViewModel(autoload: false)
        model.query = "electronic"
        model.results = PreviewData.searchResults
        return model
    }

    var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Called from `.task(id: query)`. The task is cancelled when the query
    /// changes, which cancels the debounce sleep and any in-flight request.
    func searchDebounced() async {
        guard autoload else { return }
        let term = trimmedQuery

        guard !term.isEmpty else {
            clearResults()
            return
        }

        guard term.count >= 2 else {
            results = nil
            errorMessage = nil
            isShowingCachedData = false
            isSearching = false
            return
        }

        isSearching = true
        errorMessage = nil

        do {
            try await Task.sleep(nanoseconds: 350_000_000)
        } catch {
            return
        }

        await performSearch(term)
    }

    /// Retries the current query without the debounce delay.
    func retry() async {
        guard autoload else { return }
        let term = trimmedQuery
        guard term.count >= 2 else { return }
        isSearching = true
        errorMessage = nil
        await performSearch(term)
    }

    private func clearResults() {
        results = nil
        errorMessage = nil
        isShowingCachedData = false
        isSearching = false
    }

    private func performSearch(_ term: String) async {
        // Capture the client locally so the child tasks never read
        // main-actor state directly.
        let client = self.client

        async let tracksResult: CatalogPayload<[Track]>? = try? await client.searchTracks(
            query: term, limit: 25
        )
        async let artistsResult: CatalogPayload<[Artist]>? = try? await client.searchArtists(
            query: term, limit: 10
        )
        async let playlistsResult: CatalogPayload<[CatalogPlaylist]>? = try? await client.searchPlaylists(
            query: term, limit: 12
        )

        let tracks = await tracksResult
        let artists = await artistsResult
        let playlists = await playlistsResult

        // A newer keystroke cancelled this task. Do not let old results
        // overwrite the newer search.
        guard !Task.isCancelled else { return }

        if tracks == nil && artists == nil && playlists == nil {
            if results == nil || results?.isEmpty == true {
                results = nil
                isSearching = false
                errorMessage = "Can't reach the Audius catalog. Check your connection and try again."
                return
            }
            // Keep the previous results and mark them as saved data.
            isSearching = false
            isShowingCachedData = true
            return
        }

        let combined = SearchResults(
            query: term,
            tracks: tracks?.value ?? [],
            artists: artists?.value ?? [],
            playlists: playlists?.value ?? []
        )
        results = combined
        let cachedFlags = [tracks?.isFromCache, artists?.isFromCache, playlists?.isFromCache].compactMap { $0 }
        isShowingCachedData = cachedFlags.contains(true)
        errorMessage = nil
        isSearching = false
        completedQuery = term
    }
}
