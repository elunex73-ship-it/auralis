import SwiftUI

@MainActor
struct GenreDetailView: View {
    @EnvironmentObject private var player: PlayerStore
    @StateObject private var model: GenreDetailViewModel

    init(genre: Genre, model: GenreDetailViewModel? = nil) {
        _model = StateObject(wrappedValue: model ?? GenreDetailViewModel(genre: genre))
    }

    private var genre: Genre { model.genre }

    var body: some View {
        ZStack {
            AmbientBackground(palette: player.palette)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    banner
                        .padding(.horizontal, Theme.pagePadding)

                    if model.isShowingCachedData {
                        ErrorBanner(
                            message: "You're offline. Showing tracks saved on this device.",
                            style: .info,
                            actionTitle: "Retry"
                        ) {
                            Task { await model.load(force: true) }
                        }
                        .padding(.horizontal, Theme.pagePadding)
                    }

                    content
                }
                .padding(.top, 8)
                .padding(.bottom, 32)
            }
            .refreshable {
                await model.load(force: true)
            }
        }
        .navigationTitle(genre.name)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.load()
        }
    }

    private var banner: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top) {
                Spacer(minLength: 0)
                Image(systemName: genre.symbol)
                    .font(.system(size: 58, weight: .bold))
                    .foregroundStyle(.white.opacity(0.26))
                    .accessibilityHidden(true)
            }

            Spacer(minLength: 18)

            Text("GENRE")
                .font(.caption.weight(.bold))
                .tracking(1.4)
                .foregroundStyle(.white.opacity(0.82))
            Text(genre.name)
                .font(Theme.rounded(.largeTitle, weight: .heavy))
                .foregroundStyle(.white)
                .fixedSize(horizontal: false, vertical: true)
                .shadow(color: Color.black.opacity(0.28), radius: 6, x: 0, y: 2)
                .accessibilityAddTraits(.isHeader)
        }
        .padding(20)
        .frame(maxWidth: .infinity, minHeight: 180, alignment: .bottomLeading)
        .background {
            LinearGradient(
                colors: genre.colors.map { Color(hex: $0) },
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        .clipShape(RoundedRectangle(cornerRadius: 30, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 30, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        }
        .shadow(color: Color.black.opacity(0.20), radius: 18, x: 0, y: 10)
    }

    @ViewBuilder
    private var content: some View {
        if model.isLoading && model.tracks.isEmpty {
            GlassCard {
                HStack(spacing: 14) {
                    ProgressView().tint(Theme.accent)
                    Text("Loading \(genre.name)…")
                        .font(Theme.rounded(.headline, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Theme.pagePadding)
            .accessibilityElement(children: .combine)
        } else if let error = model.errorMessage, model.tracks.isEmpty {
            EmptyStateView(
                systemImage: "wifi.slash",
                title: "Can't load this genre",
                message: error,
                actionTitle: "Try again"
            ) {
                Task { await model.load(force: true) }
            }
            .padding(.horizontal, Theme.pagePadding)
        } else if model.tracks.isEmpty {
            EmptyStateView(
                systemImage: genre.symbol,
                title: "No tracks here yet",
                message: "Try another genre or refresh in a moment.",
                actionTitle: "Refresh"
            ) {
                Task { await model.load(force: true) }
            }
            .padding(.horizontal, Theme.pagePadding)
        } else {
            VStack(spacing: 14) {
                HStack(spacing: 12) {
                    Button {
                        Haptics.tap()
                        player.play(tracks: model.tracks, startingAt: 0, title: genre.name)
                    } label: {
                        Label("Play all", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .glassButtonStyle(prominent: true)

                    GlassCircleButton(
                        systemImage: "shuffle",
                        label: "Shuffle \(genre.name)",
                        size: 50,
                        tint: Theme.controlTint
                    ) {
                        Haptics.tap()
                        if !player.isShuffled { player.toggleShuffle() }
                        player.play(tracks: model.tracks, startingAt: Int.random(in: 0..<model.tracks.count), title: genre.name)
                    }
                }
                .padding(.horizontal, Theme.pagePadding)

                GlassCard(padding: 8) {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(model.tracks.enumerated()), id: \.offset) { index, track in
                            TrackRow(
                                track: track,
                                contextTracks: model.tracks,
                                index: index,
                                contextTitle: genre.name
                            )
                            if index < model.tracks.count - 1 {
                                Divider()
                                    .padding(.leading, 64)
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
            }
        }
    }
}

@MainActor
private struct GenreDetailPreviewHost: View {
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore

    init() {
        let library = PreviewData.library()
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: PreviewData.player(library: library))
    }

    var body: some View {
        NavigationStack {
            GenreDetailView(genre: Genre.all[0], model: .preview(for: Genre.all[0]))
                .appDestinations()
        }
        .environmentObject(library)
        .environmentObject(player)
        .tint(Theme.accent)
    }
}

#Preview("Genre Detail") {
    GenreDetailPreviewHost()
}
