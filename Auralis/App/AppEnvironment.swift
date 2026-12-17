import Foundation

/// Process-wide stores. SwiftUI reads these through environment objects, and
/// the optional CarPlay scene delegate can reach the same player and library.
/// Creation is lightweight: disk reads, audio setup, and session restore run
/// later behind the splash through `StartupCoordinator`.
@MainActor
final class AppEnvironment {
    static let shared = AppEnvironment()

    let library: LibraryStore
    let player: PlayerStore
    let lyricsSettings: LyricsSettingsStore
    let startup: StartupCoordinator
    lazy var catalog: AudiusClient = .shared

    private init() {
        let library = LibraryStore(loadImmediately: false)
        let lyricsSettings = LyricsSettingsStore(loadImmediately: false)
        let player = PlayerStore(library: library, loadImmediately: false)
        self.library = library
        self.lyricsSettings = lyricsSettings
        self.player = player
        self.startup = StartupCoordinator(
            library: library,
            lyricsSettings: lyricsSettings,
            player: player
        )
    }
}
