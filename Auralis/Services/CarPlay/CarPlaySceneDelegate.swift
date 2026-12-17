import CarPlay
import Foundation

/// CarPlay entry point. CarPlay is opt-in: enable the CarPlay audio
/// entitlement and add the CarPlay scene configuration to Info.plist (see
/// README). Until then iOS never creates this scene, and the iPhone app is
/// unaffected.
final class CarPlaySceneDelegate: NSObject, CPTemplateApplicationSceneDelegate {
    private var coordinator: CarPlayCoordinator?

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didConnect interfaceController: CPInterfaceController
    ) {
        // CarPlay calls scene delegates on the main thread. `assumeIsolated`
        // lets this nonisolated delegate hand off to the main-actor coordinator.
        MainActor.assumeIsolated {
            let coordinator = CarPlayCoordinator(interfaceController: interfaceController)
            self.coordinator = coordinator
            coordinator.start()
        }
    }

    func templateApplicationScene(
        _ templateApplicationScene: CPTemplateApplicationScene,
        didDisconnectInterfaceController interfaceController: CPInterfaceController
    ) {
        MainActor.assumeIsolated {
            coordinator?.stop()
            coordinator = nil
        }
    }
}

/// Builds a simple CarPlay list of favorites, recently played songs, and
/// local playlists that shares the same `PlayerStore` as the phone UI.
@MainActor
final class CarPlayCoordinator {
    private let interfaceController: CPInterfaceController
    private let player: PlayerStore
    private let library: LibraryStore
    private var hasStarted = false

    init(interfaceController: CPInterfaceController) {
        self.interfaceController = interfaceController
        let environment = AppEnvironment.shared
        self.player = environment.player
        self.library = environment.library
    }

    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        let template = makeRootTemplate()
        interfaceController.setRootTemplate(template, animated: false, completion: nil)
    }

    func stop() {
        hasStarted = false
    }

    private func makeRootTemplate() -> CPListTemplate {
        var sections: [CPListSection] = []

        let favorites = Array(library.favoriteTracks.prefix(15))
        if !favorites.isEmpty {
            let items = favorites.map { track in
                makeItem(track: track, in: favorites, contextTitle: "Favorites")
            }
            sections.append(CPListSection(items: items, header: "Favorites", sectionIndexTitle: nil))
        }

        let recents = Array(library.recentlyPlayed.prefix(15))
        if !recents.isEmpty {
            let items = recents.map { track in
                makeItem(track: track, in: recents, contextTitle: "Recently played")
            }
            sections.append(CPListSection(items: items, header: "Recently played", sectionIndexTitle: nil))
        }

        let playlists = Array(library.playlistsByRecentUpdate.prefix(10))
        let playlistItems: [CPListItem] = playlists.map { playlist in
            let tracks = playlist.tracks
            let count = tracks.count
            let detail = count == 1 ? "1 track" : "\(count) tracks"
            let item = CPListItem(text: playlist.displayName, detailText: detail)
            let player = self.player
            item.handler = { _, completion in
                if !tracks.isEmpty {
                    Task { @MainActor in
                        player.play(tracks: tracks, startingAt: 0, title: playlist.displayName)
                    }
                }
                completion()
            }
            return item
        }
        if !playlistItems.isEmpty {
            sections.append(CPListSection(items: playlistItems, header: "Your playlists", sectionIndexTitle: nil))
        }

        if sections.isEmpty {
            let hint = CPListItem(
                text: "Nothing saved yet",
                detailText: "Favorite songs and create playlists on iPhone to see them here."
            )
            hint.handler = { _, completion in
                completion()
            }
            sections.append(CPListSection(items: [hint], header: "Auralis", sectionIndexTitle: nil))
        }

        let template = CPListTemplate(title: "Auralis", sections: sections)
        return template
    }

    private func makeItem(track: Track, in tracks: [Track], contextTitle: String) -> CPListItem {
        let detail = track.artistName
        let item = CPListItem(text: track.displayTitle, detailText: detail)
        let player = self.player
        let index = tracks.firstIndex(where: { $0.id == track.id }) ?? 0
        item.handler = { _, completion in
            Task { @MainActor in
                player.play(tracks: tracks, startingAt: index, title: contextTitle)
            }
            completion()
        }
        return item
    }
}
