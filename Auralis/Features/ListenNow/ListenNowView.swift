import SwiftUI

@MainActor
struct ListenNowView: View {
    @EnvironmentObject private var player: PlayerStore
    @EnvironmentObject private var library: LibraryStore
    @StateObject private var model: ListenNowViewModel

    init(model: ListenNowViewModel? = nil) {
        _model = StateObject(wrappedValue: model ?? ListenNowViewModel())
    }

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground(palette: player.palette)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                        if model.isShowingCachedData {
                            ErrorBanner(
                                message: "You're offline. Showing the catalog saved on this device.",
                                style: .info,
                                actionTitle: "Retry"
                            ) {
                                Task { await model.load(force: true) }
                            }
                            .padding(.horizontal, Theme.pagePadding)
                        }

                        if let error = model.errorMessage, model.shelves.isEmpty {
                            EmptyStateView(
                                systemImage: "wifi.slash",
                                title: "Can't reach the catalog",
                                message: error,
                                actionTitle: "Try again"
                            ) {
                                Task { await model.load(force: true) }
                            }
                            .padding(.horizontal, Theme.pagePadding)
                        } else if model.isLoading && model.shelves.isEmpty && model.playlists.isEmpty {
                            loadingCard
                                .padding(.horizontal, Theme.pagePadding)
                        } else if model.shelves.isEmpty && model.playlists.isEmpty {
                            EmptyStateView(
                                systemImage: "sparkles",
                                title: "Nothing here yet",
                                message: "Pull down to refresh the catalog.",
                                actionTitle: "Refresh"
                            ) {
                                Task { await model.load(force: true) }
                            }
                            .padding(.horizontal, Theme.pagePadding)
                        } else {
                            if let featured = model.shelves.first?.tracks.first {
                                HeroCard(
                                    track: featured,
                                    contextTracks: model.shelves[0].tracks,
                                    contextTitle: model.shelves[0].title
                                )
                                .padding(.horizontal, Theme.pagePadding)
                            }

                            if !library.recentlyPlayed.isEmpty {
                                ShelfSection(
                                    title: "Jump back in",
                                    subtitle: "Pick up where you left off.",
                                    tracks: Array(library.recentlyPlayed.prefix(10)),
                                    contextTitle: "Recently played"
                                )
                            }

                            ForEach(model.shelves) { shelf in
                                ShelfSection(
                                    title: shelf.title,
                                    subtitle: shelf.subtitle,
                                    tracks: shelf.tracks,
                                    contextTitle: shelf.title
                                )
                            }

                            if !model.playlists.isEmpty {
                                playlistShelf
                            }
                        }
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
                .refreshable {
                    await model.load(force: true)
                }
            }
            .navigationTitle("Listen now")
            .profileToolbarButton()
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    NavigationLink(value: AppRoute.favorites) {
                        Image(systemName: "heart")
                    }
                    .accessibilityLabel("Favorites")
                    .accessibilityHint("Opens your favorite songs.")
                }
            }
            .appDestinations()
        }
        .task {
            await model.load()
        }
    }

    private var loadingCard: some View {
        GlassCard {
            HStack(spacing: 14) {
                ProgressView()
                    .tint(Theme.accent)
                Text("Tuning the catalog…")
                    .font(Theme.rounded(.headline, weight: .semibold))
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Loading the catalog")
    }

    private var playlistShelf: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(
                title: "Playlists for you",
                subtitle: "Fresh picks from the Audius community."
            )
            .padding(.horizontal, Theme.pagePadding)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 16) {
                    ForEach(Array(model.playlists.enumerated()), id: \.offset) { _, playlist in
                        NavigationLink(value: AppRoute.catalogPlaylist(playlist)) {
                            PlaylistCard(playlist: playlist)
                        }
                        .buttonStyle(PressableButtonStyle())
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.vertical, 4)
            }
        }
    }
}

// MARK: - Hero

struct HeroCard: View {
    let track: Track
    let contextTracks: [Track]
    let contextTitle: String

    @EnvironmentObject private var player: PlayerStore

    var body: some View {
        VStack(spacing: 0) {
            ZStack(alignment: .bottomLeading) {
                ArtworkView(urls: track.artworkURLs, cornerRadius: 0, symbol: "sparkles")
                    .frame(height: 220)
                    .frame(maxWidth: .infinity)

                LinearGradient(
                    colors: [Color.black.opacity(0.04), Color.black.opacity(0.78)],
                    startPoint: .top,
                    endPoint: .bottom
                )
                .frame(height: 220)

                VStack(alignment: .leading, spacing: 5) {
                    Text("FEATURED")
                        .font(.caption.weight(.bold))
                        .tracking(1.4)
                        .foregroundStyle(.white.opacity(0.82))
                    Text(track.displayTitle)
                        .font(Theme.rounded(.title2, weight: .bold))
                        .foregroundStyle(.white)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .shadow(color: Color.black.opacity(0.35), radius: 6, x: 0, y: 2)
                    Text(track.artistName)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.white.opacity(0.86))
                        .lineLimit(1)
                }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            VStack(alignment: .leading, spacing: 14) {
                Text("Sound, shaped in glass.")
                    .font(Theme.rounded(.title, weight: .heavy))
                    .foregroundStyle(.white)
                    .fixedSize(horizontal: false, vertical: true)
                Text("Independent music from Audius. No ads, no interruptions.")
                    .font(.subheadline)
                    .foregroundStyle(.white.opacity(0.74))
                    .fixedSize(horizontal: false, vertical: true)

                HStack(spacing: 12) {
                    Button {
                        Haptics.tap()
                        player.play(tracks: contextTracks, startingAt: 0, title: contextTitle)
                    } label: {
                        Label("Play trending", systemImage: "play.fill")
                    }
                    .glassButtonStyle(prominent: true)
                    .accessibilityHint("Starts the trending shelf from the top.")

                    Button {
                        Haptics.tap()
                        if !player.isShuffled { player.toggleShuffle() }
                        player.play(tracks: contextTracks, startingAt: 0, title: contextTitle)
                    } label: {
                        Label("Shuffle", systemImage: "shuffle")
                            .font(Theme.rounded(.headline, weight: .semibold))
                            .foregroundStyle(.white)
                            .padding(.horizontal, 6)
                            .padding(.vertical, 12)
                    }
                    .buttonStyle(.plain)
                    .accessibilityHint("Turns on shuffle and starts the trending shelf.")
                }
                .padding(.top, 2)
            }
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Color(hex: 0x150F22))
        }
        .clipShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous)
                .strokeBorder(Color.white.opacity(0.12), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.30), radius: 24, x: 0, y: 14)
        .accessibilityElement(children: .contain)
    }
}

// MARK: - Shelves

struct ShelfSection: View {
    let title: String
    var subtitle: String? = nil
    let tracks: [Track]
    let contextTitle: String

    @EnvironmentObject private var player: PlayerStore

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(title: title, subtitle: subtitle)
                .padding(.horizontal, Theme.pagePadding)

            ScrollView(.horizontal, showsIndicators: false) {
                LazyHStack(alignment: .top, spacing: 14) {
                    ForEach(Array(tracks.enumerated()), id: \.offset) { index, track in
                        TrackCard(
                            track: track,
                            isCurrent: player.currentTrack?.id == track.id,
                            isPlaying: player.isPlaying
                        ) {
                            Haptics.tap()
                            player.play(tracks: tracks, startingAt: index, title: contextTitle)
                        }
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.vertical, 4)
            }
        }
    }
}

@MainActor
private struct ListenNowPreviewHost: View {
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore
    @StateObject private var ui: AppUIState

    init() {
        let library = PreviewData.library()
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: PreviewData.player(library: library))
        _ui = StateObject(wrappedValue: AppUIState())
    }

    var body: some View {
        ListenNowView(model: .preview)
            .environmentObject(library)
            .environmentObject(player)
            .environmentObject(ui)
            .tint(Theme.accent)
    }
}

#Preview("Listen Now") {
    ListenNowPreviewHost()
}

#Preview("Listen Now – Loading") {
    NavigationStack {
        ScrollView {
            GlassCard {
                HStack(spacing: 14) {
                    ProgressView().tint(Theme.accent)
                    Text("Tuning the catalog…")
                        .font(Theme.rounded(.headline, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding()
        }
        .navigationTitle("Listen now")
    }
}

#Preview("Hero Card") {
    PreviewShell { _, _ in
        ScrollView {
            HeroCard(
                track: PreviewData.tracks[0],
                contextTracks: PreviewData.tracks,
                contextTitle: "Trending this week"
            )
            .padding()
        }
        .background(Color(.systemBackground))
    }
}
