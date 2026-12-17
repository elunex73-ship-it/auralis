import SwiftUI

@MainActor
struct BrowseView: View {
    @EnvironmentObject private var player: PlayerStore
    @StateObject private var model: BrowseViewModel

    init(model: BrowseViewModel? = nil) {
        _model = StateObject(wrappedValue: model ?? BrowseViewModel())
    }

    private let columns = [
        GridItem(.flexible(), spacing: 14),
        GridItem(.flexible(), spacing: 14)
    ]

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground(palette: player.palette)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                        genreSection
                        playlistSection
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
                .refreshable {
                    await model.load(force: true)
                }
            }
            .navigationTitle("Browse")
            .profileToolbarButton()
            .appDestinations()
        }
        .task {
            await model.load()
        }
    }

    private var genreSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(
                title: "Find a lane",
                subtitle: "Pick a genre and let the catalog take over."
            )
            .padding(.horizontal, Theme.pagePadding)

            LazyVGrid(columns: columns, spacing: 14) {
                ForEach(Genre.all) { genre in
                    NavigationLink(value: AppRoute.genre(genre.name)) {
                        GenreCard(genre: genre)
                    }
                    .buttonStyle(PressableButtonStyle())
                }
            }
            .padding(.horizontal, Theme.pagePadding)
        }
    }

    private var playlistSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(
                title: "Popular playlists",
                subtitle: "Fresh picks from the Audius community."
            )
            .padding(.horizontal, Theme.pagePadding)

            if model.isShowingCachedData {
                ErrorBanner(
                    message: "You're offline. Showing playlists saved on this device.",
                    style: .info,
                    actionTitle: "Retry"
                ) {
                    Task { await model.load(force: true) }
                }
                .padding(.horizontal, Theme.pagePadding)
            }

            if model.isLoading && model.playlists.isEmpty {
                GlassCard {
                    HStack(spacing: 14) {
                        ProgressView().tint(Theme.accent)
                        Text("Gathering playlists…")
                            .font(Theme.rounded(.headline, weight: .semibold))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
                .accessibilityElement(children: .combine)
                .accessibilityLabel("Loading playlists")
            } else if let error = model.errorMessage, model.playlists.isEmpty {
                EmptyStateView(
                    systemImage: "wifi.slash",
                    title: "Playlists are out of reach",
                    message: error,
                    actionTitle: "Try again"
                ) {
                    Task { await model.load(force: true) }
                }
                .padding(.horizontal, Theme.pagePadding)
            } else if model.playlists.isEmpty {
                EmptyStateView(
                    systemImage: "music.note.list",
                    title: "No playlists yet",
                    message: "Pull down to refresh the community picks.",
                    actionTitle: "Refresh"
                ) {
                    Task { await model.load(force: true) }
                }
                .padding(.horizontal, Theme.pagePadding)
            } else {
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
}

/// Gradient tile for a genre entry point.
struct GenreCard: View {
    let genre: Genre

    var body: some View {
        ZStack(alignment: .bottomLeading) {
            LinearGradient(
                colors: genre.colors.map { Color(hex: $0) },
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )

            Image(systemName: genre.symbol)
                .font(.system(size: 46, weight: .bold))
                .foregroundStyle(.white.opacity(0.24))
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
                .padding(12)
                .accessibilityHidden(true)

            Text(genre.name)
                .font(Theme.rounded(.headline, weight: .bold))
                .foregroundStyle(.white)
                .lineLimit(2)
                .minimumScaleFactor(0.8)
                .multilineTextAlignment(.leading)
                .padding(14)
                .shadow(color: Color.black.opacity(0.28), radius: 4, x: 0, y: 1)
        }
        .frame(height: 112)
        .frame(maxWidth: .infinity)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay {
            RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(Color.white.opacity(0.18), lineWidth: 1)
        }
        .overlay(alignment: .topLeading) {
            // Soft specular highlight in the top corner.
            Ellipse()
                .fill(Color.white.opacity(0.16))
                .frame(width: 110, height: 50)
                .blur(radius: 22)
                .offset(x: -24, y: -24)
                .allowsHitTesting(false)
        }
        .shadow(color: Color.black.opacity(0.16), radius: 12, x: 0, y: 8)
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Genre: \(genre.name)")
        .accessibilityHint("Double tap to explore \(genre.name) tracks.")
        .accessibilityAddTraits(.isButton)
    }
}

@MainActor
private struct BrowsePreviewHost: View {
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
        BrowseView(model: .preview)
            .environmentObject(library)
            .environmentObject(player)
            .environmentObject(ui)
            .tint(Theme.accent)
    }
}

#Preview("Browse") {
    BrowsePreviewHost()
}

#Preview("Genre Cards") {
    LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 14) {
        ForEach(Genre.all) { GenreCard(genre: $0) }
    }
    .padding()
    .background(Color(.systemBackground))
}
