import SwiftUI

/// Navigation values shared by every tab's `NavigationStack`.
enum AppRoute: Hashable {
    case artist(Artist)
    case catalogPlaylist(CatalogPlaylist)
    case genre(String)
    case favorites
    case localPlaylist(UUID)
}

/// Resolves an `AppRoute` into its destination screen.
struct AppRouteDestination: View {
    let route: AppRoute

    var body: some View {
        switch route {
        case .artist(let artist):
            ArtistDetailView(artist: artist)
        case .catalogPlaylist(let playlist):
            CatalogPlaylistDetailView(playlist: playlist)
        case .genre(let name):
            GenreDetailView(genre: Genre.named(name))
        case .favorites:
            FavoritesView()
        case .localPlaylist(let id):
            LocalPlaylistDetailView(playlistID: id)
        }
    }
}

extension View {
    /// Adds the shared destination table to a tab's `NavigationStack` root.
    func appDestinations() -> some View {
        navigationDestination(for: AppRoute.self) { route in
            AppRouteDestination(route: route)
        }
    }
}

#Preview("Route Destination") {
    PreviewShell { _, _ in
        NavigationStack {
            AppRouteDestination(route: .favorites)
        }
    }
}
