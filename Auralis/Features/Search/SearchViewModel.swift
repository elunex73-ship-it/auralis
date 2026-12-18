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
    func searchDebounced(signals: LibraryArtistSignals = LibraryArtistSignals()) async {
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

        await performSearch(term, signals: signals)
    }

    /// Retries the current query without the debounce delay.
    func retry(signals: LibraryArtistSignals = LibraryArtistSignals()) async {
        guard autoload else { return }
        let term = trimmedQuery
        guard term.count >= 2 else { return }
        isSearching = true
        errorMessage = nil
        await performSearch(term, signals: signals)
    }

    private func clearResults() {
        results = nil
        errorMessage = nil
        isShowingCachedData = false
        isSearching = false
    }

    private func performSearch(_ term: String, signals: LibraryArtistSignals) async {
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

        guard !Task.isCancelled else { return }

        // Rank the typed name with the MusicBrainz catalog plus the Audius
        // results so well-known artists come first and namesakes are listed
        // below with country, years and genres.
        let ranking = await ArtistCatalogService.shared.rank(
            query: term,
            audiusArtists: artists?.value ?? [],
            signals: signals
        )

        // A newer keystroke cancelled this task. Do not let old results
        // overwrite the newer search.
        guard !Task.isCancelled else { return }

        if tracks == nil && artists == nil && playlists == nil && ranking.allArtists.isEmpty {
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
            artists: Self.orderedArtists(from: ranking, limit: 10),
            playlists: playlists?.value ?? []
        )
        results = combined
        let cachedFlags = [tracks?.isFromCache, artists?.isFromCache, playlists?.isFromCache, ranking.isFromCache].compactMap { $0 }
        isShowingCachedData = cachedFlags.contains(true)
        errorMessage = nil
        isSearching = false
        completedQuery = term
    }

    /// Best match first, then the other ranked artists, without duplicates.
    nonisolated static func orderedArtists(from ranking: ArtistSearchRanking, limit: Int = 10) -> [Artist] {
        var merged: [Artist] = []
        var seen = Set<String>()
        for candidate in ranking.allArtists {
            guard merged.count < limit else { break }
            let key = LyricsMatch.key(candidate.displayName)
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            merged.append(candidate)
        }
        return merged
    }
}
