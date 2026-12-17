import SwiftUI

@MainActor
struct LibraryView: View {
    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerStore

    @State private var showCreateSheet = false
    @State private var showSettings = false
    @State private var showSpotifyImport = false

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground(palette: player.palette)

                ScrollView {
                    LazyVStack(alignment: .leading, spacing: Theme.sectionSpacing) {
                        favoritesCard
                            .padding(.horizontal, Theme.pagePadding)

                        playlistsSection
                        recentlyPlayedSection
                        followedArtistsSection
                    }
                    .padding(.top, 8)
                    .padding(.bottom, 32)
                }
            }
            .navigationTitle("Library")
            .toolbar {
                ToolbarItemGroup(placement: .topBarTrailing) {
                    Button {
                        Haptics.tap()
                        showSettings = true
                    } label: {
                        Image(systemName: "gearshape")
                    }
                    .accessibilityLabel("Settings")
                    .accessibilityHint("Opens lyric styles, timing and sources.")

                    Menu {
                        Button {
                            Haptics.tap()
                            showCreateSheet = true
                        } label: {
                            Label("New Playlist", systemImage: "plus")
                        }

                        Button {
                            Haptics.tap()
                            showSpotifyImport = true
                        } label: {
                            Label("Import from Spotify", systemImage: "square.and.arrow.down")
                        }
                    } label: {
                        Image(systemName: "plus")
                    }
                    .accessibilityLabel("Add")
                    .accessibilityHint("Creates a playlist or imports one from Spotify.")
                }
            }
            .sheet(isPresented: $showCreateSheet) {
                PlaylistEditorSheet()
            }
            .sheet(isPresented: $showSettings) {
                SettingsView()
            }
            .sheet(isPresented: $showSpotifyImport) {
                SpotifyImportView()
            }
            .appDestinations()
        }
    }

    // MARK: - Favorites summary

    private var favoritesCard: some View {
        let count = library.favoriteTracks.count
        let duration = library.favoriteTracks.reduce(0) { $0 + $1.duration }
        let subtitle: String = {
            guard count > 0 else { return "Songs you love will live here." }
            let label = count == 1 ? "1 song" : "\(count) songs"
            return "\(label)  ·  \(TimeFormat.totalDuration(duration))"
        }()

        return NavigationLink(value: AppRoute.favorites) {
            HStack(spacing: 14) {
                ZStack {
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: 0xC7244D), Color(hex: 0x7C3AED)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                    Image(systemName: "heart.fill")
                        .font(.system(size: 24, weight: .bold))
                        .foregroundStyle(.white)
                }
                .frame(width: 58, height: 58)
                .accessibilityHidden(true)

                VStack(alignment: .leading, spacing: 3) {
                    Text("Favorites")
                        .font(Theme.rounded(.title3, weight: .bold))
                        .foregroundStyle(.primary)
                    Text(subtitle)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                }

                Spacer(minLength: 8)

                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .bold))
                    .foregroundStyle(.tertiary)
                    .accessibilityHidden(true)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .glassSurface(cornerRadius: Theme.cardCornerRadius)
            .contentShape(RoundedRectangle(cornerRadius: Theme.cardCornerRadius, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Favorites. \(subtitle)")
        .accessibilityHint("Double tap to open your favorite songs.")
        .accessibilityAddTraits(.isButton)
    }

    // MARK: - Playlists

    private var playlistsSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            SectionHeader(
                title: "Your playlists",
                subtitle: library.playlists.isEmpty ? nil : "Sets you built on this device."
            )
            .padding(.horizontal, Theme.pagePadding)

            if library.playlists.isEmpty {
                EmptyStateView(
                    systemImage: "music.note.list",
                    title: "No playlists yet",
                    message: "Build a set for late nights, long drives, or slow mornings.",
                    actionTitle: "Create playlist"
                ) {
                    Haptics.tap()
                    showCreateSheet = true
                }
                .padding(.horizontal, Theme.pagePadding)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 16) {
                        ForEach(library.playlistsByRecentUpdate) { playlist in
                            NavigationLink(value: AppRoute.localPlaylist(playlist.id)) {
                                UserPlaylistCard(playlist: playlist)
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

    // MARK: - History

    @ViewBuilder
    private var recentlyPlayedSection: some View {
        if !library.recentlyPlayed.isEmpty {
            ShelfSection(
                title: "Recently played",
                subtitle: "Back to the songs you had on.",
                tracks: Array(library.recentlyPlayed.prefix(12)),
                contextTitle: "Recently played"
            )
        }
    }

    // MARK: - Followed artists

    @ViewBuilder
    private var followedArtistsSection: some View {
        if !library.followedArtists.isEmpty {
            VStack(alignment: .leading, spacing: 14) {
                SectionHeader(
                    title: "Artists you follow",
                    subtitle: "Saved on this device for quick access."
                )
                .padding(.horizontal, Theme.pagePadding)

                ScrollView(.horizontal, showsIndicators: false) {
                    LazyHStack(alignment: .top, spacing: 16) {
                        ForEach(library.followedArtists) { artist in
                            NavigationLink(value: AppRoute.artist(artist)) {
                                ArtistChipCard(artist: artist)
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

@MainActor
private struct LibraryPreviewHost: View {
    let empty: Bool

    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore
    @StateObject private var lyricsSettings: LyricsSettingsStore

    init(empty: Bool = false) {
        self.empty = empty
        let library = empty ? PreviewData.emptyLibrary() : PreviewData.library()
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: PreviewData.player(library: library))
        _lyricsSettings = StateObject(wrappedValue: LyricsSettingsStore(fileURL: nil, observeRoute: false))
    }

    var body: some View {
        LibraryView()
            .environmentObject(library)
            .environmentObject(player)
            .environmentObject(lyricsSettings)
            .tint(Theme.accent)
    }
}

#Preview("Library") {
    LibraryPreviewHost()
}

#Preview("Library – Empty") {
    LibraryPreviewHost(empty: true)
}
