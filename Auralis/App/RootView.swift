import SwiftUI

/// App root. Chooses the Liquid Glass or classic shell by OS version and
/// presents Now Playing as a root-level overlay so the artwork can morph
/// from the mini-player with matched geometry.
@MainActor
struct RootView: View {
    @EnvironmentObject private var player: PlayerStore
    @EnvironmentObject private var ui: AppUIState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    @State private var isNowPlayingPresented = false
    @Namespace private var nowPlayingNamespace

    var body: some View {
        ZStack {
            shell

            if isNowPlayingPresented, player.currentTrack != nil {
                NowPlayingView(namespace: nowPlayingNamespace, onClose: closeNowPlaying)
                    .transition(.opacity)
                    .zIndex(10)
            }
        }
        .onChange(of: player.currentTrack?.id) { _, newValue in
            if newValue == nil, isNowPlayingPresented {
                setNowPlaying(false)
            }
        }
    }

    @ViewBuilder
    private var shell: some View {
        if #available(iOS 26.0, *) {
            LiquidGlassTabShell(
                selection: $ui.selectedTab,
                showMiniPlayer: !isNowPlayingPresented,
                namespace: nowPlayingNamespace,
                onExpandMiniPlayer: openNowPlaying
            )
        } else {
            ClassicTabShell(
                selection: $ui.selectedTab,
                showMiniPlayer: !isNowPlayingPresented,
                namespace: nowPlayingNamespace,
                onExpandMiniPlayer: openNowPlaying
            )
        }
    }

    private func openNowPlaying() {
        setNowPlaying(true)
    }

    private func closeNowPlaying() {
        setNowPlaying(false)
    }

    private func setNowPlaying(_ presented: Bool) {
        let animation: Animation? = reduceMotion
            ? .easeInOut(duration: 0.2)
            : NowPlayingTransition.spring
        withAnimation(animation) {
            isNowPlayingPresented = presented
        }
    }
}

@MainActor
private struct RootPreviewHost: View {
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore
    @StateObject private var lyricsSettings: LyricsSettingsStore
    @StateObject private var theme: ThemeStore
    @StateObject private var ui: AppUIState

    init() {
        let library = PreviewData.library()
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: PreviewData.player(library: library))
        _lyricsSettings = StateObject(wrappedValue: LyricsSettingsStore(fileURL: nil, observeRoute: false))
        _theme = StateObject(wrappedValue: ThemeStore(fileURL: nil))
        _ui = StateObject(wrappedValue: AppUIState())
    }

    var body: some View {
        RootView()
            .environmentObject(library)
            .environmentObject(player)
            .environmentObject(lyricsSettings)
            .environmentObject(theme)
            .environmentObject(ui)
            .tint(Theme.accent)
    }
}

#Preview("Root Shell") {
    RootPreviewHost()
}
