import Foundation

/// One horizontal shelf of tracks on Listen Now.
struct DiscoverShelf: Identifiable, Hashable, Sendable {
    let id: String
    let title: String
    let subtitle: String?
    let tracks: [Track]
}

/// Everything a search returns, grouped for the results screen.
struct SearchResults: Hashable, Sendable {
    let query: String
    let tracks: [Track]
    let artists: [Artist]
    let playlists: [CatalogPlaylist]

    var isEmpty: Bool {
        tracks.isEmpty && artists.isEmpty && playlists.isEmpty
    }

    static let empty = SearchResults(query: "", tracks: [], artists: [], playlists: [])
}

/// A value plus where it came from. `isFromCache` lets the UI tell the
/// listener when the catalog is coming from disk because the network failed.
struct CatalogPayload<Value: Sendable>: Sendable {
    let value: Value
    let isFromCache: Bool
}
