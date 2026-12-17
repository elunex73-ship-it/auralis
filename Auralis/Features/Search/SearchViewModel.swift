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
        // Popular artists (with Spotify monthly listeners when public) come
        // first so a search for "alex g" shows Alex G, not random accounts.
        async let popularResult: [Artist] = ArtistPopularityService.shared.popularArtists(
            query: term, limit: 6
        )

        let tracks = await tracksResult
        let artists = await artistsResult
        let playlists = await playlistsResult
        let popularArtists = await popularResult

        // A newer keystroke cancelled this task. Do not let old results
        // overwrite the newer search.
        guard !Task.isCancelled else { return }

        if tracks == nil && artists == nil && playlists == nil && popularArtists.isEmpty {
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
            artists: Self.mergeArtists(popular: popularArtists, audius: artists?.value ?? []),
            playlists: playlists?.value ?? []
        )
        results = combined
        let cachedFlags = [tracks?.isFromCache, artists?.isFromCache, playlists?.isFromCache].compactMap { $0 }
        isShowingCachedData = cachedFlags.contains(true)
        errorMessage = nil
        isSearching = false
        completedQuery = term
    }

    /// Puts popular artists first, then catalog artists, removing duplicates
    /// by name.
    static func mergeArtists(popular: [Artist], audius: [Artist], limit: Int = 10) -> [Artist] {
        var merged: [Artist] = []
        var seen = Set<String>()
        for candidate in popular + audius {
            guard merged.count < limit else { break }
            let key = LyricsMatch.key(candidate.displayName)
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            merged.append(candidate)
        }
        return merged
    }
}
