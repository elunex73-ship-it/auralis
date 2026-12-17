import SwiftUI

/// Auralis: Sound, shaped in glass.
/// A native, ad-free music client for the public Audius catalog.
@main
struct AuralisApp: App {
    @Environment(\.scenePhase) private var scenePhase

    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore
    @StateObject private var lyricsSettings: LyricsSettingsStore
    @StateObject private var startup: StartupCoordinator
    @StateObject private var theme: ThemeStore
    @StateObject private var ui: AppUIState

    init() {
        let environment = AppEnvironment.shared
        _library = StateObject(wrappedValue: environment.library)
        _player = StateObject(wrappedValue: environment.player)
        _lyricsSettings = StateObject(wrappedValue: environment.lyricsSettings)
        _startup = StateObject(wrappedValue: environment.startup)
        _theme = StateObject(wrappedValue: ThemeStore())
        _ui = StateObject(wrappedValue: AppUIState())
    }

    var body: some Scene {
        WindowGroup {
            AppRootView()
                .environmentObject(library)
                .environmentObject(player)
                .environmentObject(lyricsSettings)
                .environmentObject(startup)
                .environmentObject(theme)
                .environmentObject(ui)
                .tint(Theme.accent)
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase != .active, startup.isFinished {
                        player.persistNow()
                    }
                }
        }
    }
}
