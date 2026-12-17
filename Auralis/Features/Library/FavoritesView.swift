import SwiftUI

@MainActor
struct FavoritesView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerStore

    private var favorites: [Track] { library.favoriteTracks }

    var body: some View {
        ZStack {
            AmbientBackground(palette: player.palette)

            if favorites.isEmpty {
                ScrollView {
                    EmptyStateView(
                        systemImage: "heart",
                        title: "No favorites yet",
                        message: "Tap the heart on any song to keep it close. Your favorites stay on this device.",
                        actionTitle: nil,
                        action: nil
                    )
                    .padding(.top, 40)
                    .padding(.horizontal, Theme.pagePadding)
                }
            } else {
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 20) {
                        header
                            .padding(.horizontal, Theme.pagePadding)
                        trackList
                            .padding(.horizontal, Theme.pagePadding)
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
            }
        }
        .navigationTitle("Favorites")
        .navigationBarTitleDisplayMode(.inline)
    }

    private var totalDuration: TimeInterval {
        favorites.reduce(0) { $0 + $1.duration }
    }

    private var summaryLine: String {
        let count = favorites.count
        let label = count == 1 ? "1 song" : "\(count) songs"
        return "\(label)  ·  \(TimeFormat.totalDuration(totalDuration))"
    }

    private var header: some View {
        VStack(spacing: 14) {
            ZStack {
                RoundedRectangle(cornerRadius: 30, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(hex: 0xC7244D), Color(hex: 0x7C3AED)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .frame(width: 112, height: 112)
                    .shadow(color: Color.black.opacity(0.22), radius: 18, x: 0, y: 10)
                Image(systemName: "heart.fill")
                    .font(.system(size: 44, weight: .bold))
                    .foregroundStyle(.white)
            }
            .accessibilityHidden(true)

            Text("Songs you love")
                .font(Theme.rounded(.title, weight: .heavy))
                .multilineTextAlignment(.center)
                .accessibilityAddTraits(.isHeader)

            Text(summaryLine)
                .font(.footnote)
                .foregroundStyle(.secondary)

            HStack(spacing: 12) {
                Button {
                    Haptics.tap()
                    player.play(tracks: favorites, startingAt: 0, title: "Favorites")
                } label: {
                    Label("Play all", systemImage: "play.fill")
                        .frame(maxWidth: .infinity)
                }
                .glassButtonStyle(prominent: true)
                .accessibilityHint("Plays your favorites from the top.")

                GlassCircleButton(
                    systemImage: "shuffle",
                    label: "Shuffle favorites",
                    size: 50,
                    tint: Theme.controlTint
                ) {
                    guard !favorites.isEmpty else { return }
                    if !player.isShuffled { player.toggleShuffle() }
                    player.play(
                        tracks: favorites,
                        startingAt: Int.random(in: 0..<favorites.count),
                        title: "Favorites"
                    )
                }
            }
            .frame(maxWidth: 420)
            .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
    }

    private var trackList: some View {
        let tracks = favorites
        return GlassCard(padding: 8) {
            LazyVStack(spacing: 0) {
                ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                    TrackRow(
                        track: track,
                        contextTracks: tracks,
                        index: index,
                        contextTitle: "Favorites"
                    )
                    if index < tracks.count - 1 {
                        Divider()
                            .padding(.leading, 64)
                    }
                }
            }
        }
        .animation(.spring(response: 0.4, dampingFraction: 0.85), value: tracks.map(\.id))
    }
}

@MainActor
private struct FavoritesPreviewHost: View {
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore

    init() {
        let library = PreviewData.library()
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: PreviewData.player(library: library))
    }

    var body: some View {
        NavigationStack {
            FavoritesView()
                .appDestinations()
        }
        .environmentObject(library)
        .environmentObject(player)
        .tint(Theme.accent)
    }
}

#Preview("Favorites") {
    FavoritesPreviewHost()
}

#Preview("Favorites – Empty") {
    NavigationStack {
        FavoritesView()
    }
    .environmentObject(PreviewData.emptyLibrary())
    .environmentObject(PreviewData.player(library: PreviewData.emptyLibrary()))
    .tint(Theme.accent)
}
