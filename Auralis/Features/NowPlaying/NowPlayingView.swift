import SwiftUI

/// Full-screen Now Playing overlay. The artwork shares a matched geometry
/// ID with `MiniPlayerBar`, so expanding and closing feels like the same
/// object moving between two sizes. Reduce Motion swaps the morph for a fade.
@MainActor
struct NowPlayingView: View {
    let namespace: Namespace.ID
    let onClose: () -> Void

    @EnvironmentObject private var player: PlayerStore
    @EnvironmentObject private var library: LibraryStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    @State private var showQueue = false
    @State private var showAddToPlaylist = false
    @State private var showLyrics = false
    @State private var showCredits = false
    @State private var artistToShow: Artist?

    var body: some View {
        ZStack {
            NowPlayingBackground(palette: player.palette)

            if let track = player.currentTrack {
                GeometryReader { proxy in
                    let isAccessibilitySize = dynamicTypeSize.isAccessibilitySize
                    let artSize = min(
                        proxy.size.width - 64,
                        max(140, proxy.size.height * (isAccessibilitySize ? 0.27 : 0.40))
                    )

                    VStack(spacing: 0) {
                        topBar

                        Spacer(minLength: 6)

                        artwork(for: track, size: artSize)

                        Spacer(minLength: 10)

                        infoBlock(for: track)

                        if let message = player.errorMessage {
                            ErrorBanner(
                                message: message,
                                style: .error,
                                actionTitle: "Retry"
                            ) {
                                Haptics.tap()
                                player.retry()
                            }
                            .padding(.horizontal, 8)
                            .padding(.top, 10)
                        }

                        ScrubBar(
                            position: player.position,
                            duration: max(player.duration, track.duration),
                            onSeek: { player.seek(to: $0) }
                        )
                        .padding(.top, 14)

                        NowPlayingTransportControls()
                            .padding(.top, 8)

                        NowPlayingUtilityBar(
                            track: track,
                            onAddToPlaylist: { showAddToPlaylist = true },
                            onShowLyrics: { showLyrics = true },
                            onShowCredits: { showCredits = true }
                        )
                        .padding(.top, 12)
                    }
                    .padding(.horizontal, 24)
                    .padding(.top, 6)
                    .padding(.bottom, 6)
                    .frame(width: proxy.size.width, height: proxy.size.height, alignment: .top)
                }
            }
        }
        .sheet(isPresented: $showQueue) {
            QueueSheet()
        }
        .sheet(isPresented: $showAddToPlaylist) {
            if let track = player.currentTrack {
                AddToPlaylistSheet(track: track)
            }
        }
        .sheet(isPresented: $showCredits) {
            if let track = player.currentTrack {
                CreditsSheet(track: track)
            }
        }
        .sheet(item: $artistToShow) { artist in
            ArtistSheet(artist: artist)
        }
        .fullScreenCover(isPresented: $showLyrics) {
            LyricsView()
        }
    }

    // MARK: - Top bar

    private var topBar: some View {
        HStack(spacing: 10) {
            GlassCircleButton(systemImage: "chevron.down", label: "Close Now Playing", size: 44) {
                onClose()
            }

            VStack(spacing: 1) {
                Text("PLAYING FROM")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                Text(player.contextTitle)
                    .font(Theme.rounded(.footnote, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Playing from \(player.contextTitle)")

            GlassCircleButton(
                systemImage: "list.bullet",
                label: "Queue",
                size: 44,
                tint: showQueue ? Theme.controlTint : nil,
                isActive: showQueue
            ) {
                showQueue = true
            }
            .accessibilityValue(player.upNext.count == 1 ? "1 song up next" : "\(player.upNext.count) songs up next")
        }
    }

    // MARK: - Artwork

    @ViewBuilder
    private func artwork(for track: Track, size: CGFloat) -> some View {
        let base = ArtworkView(urls: track.artworkURLs, cornerRadius: 34, symbol: "music.note")
            .frame(width: size, height: size)
            .overlay {
                RoundedRectangle(cornerRadius: 34, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: [Color.white.opacity(0.58), Color.white.opacity(0.06)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 1
                    )
            }
            .shadow(color: Color.black.opacity(0.34), radius: 30, x: 0, y: 18)
            .accessibilityLabel("Album art for \(track.displayTitle)")

        if reduceMotion {
            base
        } else {
            base.matchedGeometryEffect(id: NowPlayingTransition.artworkID, in: namespace)
        }
    }

    // MARK: - Track info

    private func infoBlock(for track: Track) -> some View {
        VStack(spacing: 6) {
            Text(track.displayTitle)
                .font(Theme.rounded(.title2, weight: .bold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.center)
                .frame(maxWidth: 520)
                .accessibilityAddTraits(.isHeader)

            HStack(spacing: 8) {
                Button {
                    Haptics.tap()
                    artistToShow = track.artistSummary
                } label: {
                    Text(track.artistName)
                        .font(Theme.rounded(.title3, weight: .semibold))
                        .foregroundStyle(Theme.accent)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Artist \(track.artistName)")
                .accessibilityHint("Opens artist details.")

                if let genre = track.genre, !genre.isEmpty {
                    Text("·")
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                    Text(genre)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: 520)
        }
        .padding(.horizontal, 4)
    }
}

@MainActor
private struct NowPlayingPreviewHost: View {
    @Namespace private var namespace
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore
    @StateObject private var lyricsSettings: LyricsSettingsStore

    init() {
        let library = PreviewData.library()
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: PreviewData.player(library: library))
        _lyricsSettings = StateObject(wrappedValue: LyricsSettingsStore(fileURL: nil, observeRoute: false))
    }

    var body: some View {
        NowPlayingView(namespace: namespace, onClose: {})
            .environmentObject(library)
            .environmentObject(player)
            .environmentObject(lyricsSettings)
            .tint(Theme.accent)
    }
}

#Preview("Now Playing") {
    NowPlayingPreviewHost()
}
