import SwiftUI

@MainActor
struct CatalogPlaylistDetailView: View {
    @EnvironmentObject private var player: PlayerStore
    @StateObject private var model: CatalogPlaylistDetailViewModel

    init(playlist: CatalogPlaylist, model: CatalogPlaylistDetailViewModel? = nil) {
        _model = StateObject(wrappedValue: model ?? CatalogPlaylistDetailViewModel(playlist: playlist))
    }

    private var playlist: CatalogPlaylist { model.playlist }

    var body: some View {
        ZStack {
            AmbientBackground(palette: player.palette)

            ScrollView {
                LazyVStack(alignment: .leading, spacing: 20) {
                    header
                        .padding(.horizontal, Theme.pagePadding)

                    if model.isShowingCachedData {
                        ErrorBanner(
                            message: "You're offline. Showing this \(playlist.kindLabel.lowercased()) saved on this device.",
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
        .navigationTitle(playlist.displayName)
        .navigationBarTitleDisplayMode(.inline)
        .task {
            await model.load()
        }
    }

    // MARK: - Header

    private var header: some View {
        VStack(spacing: 14) {
            ArtworkView(
                urls: playlist.artworkURLs,
                cornerRadius: 28,
                symbol: playlist.isAlbum ? "square.stack.fill" : "music.note.list"
            )
            .frame(width: 236, height: 236)
            .shadow(color: Color.black.opacity(0.26), radius: 24, x: 0, y: 14)
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.14), lineWidth: 1)
            }
            .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text(playlist.kindLabel.uppercased())
                    .font(.caption.weight(.bold))
                    .tracking(1.4)
                    .foregroundStyle(Theme.accent)

                Text(playlist.displayName)
                    .font(Theme.rounded(.title, weight: .heavy))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                if !playlist.ownerID.isEmpty {
                    NavigationLink(value: AppRoute.artist(playlist.owner)) {
                        HStack(spacing: 8) {
                            ArtworkView(urls: playlist.ownerAvatarURLs, cornerRadius: 12, symbol: "person.fill")
                                .frame(width: 26, height: 26)
                                .clipShape(Circle())
                                .accessibilityHidden(true)
                            Text(playlist.ownerName)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(Theme.accent)
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 12)
                        .padding(.vertical, 6)
                        .glassCapsule(interactive: true)
                    }
                    .buttonStyle(PressableButtonStyle())
                    .accessibilityLabel("Artist: \(playlist.ownerName)")
                    .accessibilityHint("Double tap to open the artist page.")
                }

                Text(summaryLine)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if !playlist.description.isEmpty {
                Text(playlist.description)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(5)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
            }

            actionRow
                .padding(.top, 2)
        }
        .frame(maxWidth: .infinity)
    }

    private var summaryLine: String {
        let count = model.tracks.isEmpty ? playlist.trackCount : model.tracks.count
        let trackLabel = count == 1 ? "1 track" : "\(count) tracks"
        let total = model.tracks.reduce(0) { $0 + $1.duration }
        if total > 0 {
            return "\(trackLabel)  ·  \(TimeFormat.totalDuration(total))"
        }
        return trackLabel
    }

    private var actionRow: some View {
        HStack(spacing: 12) {
            Button {
                Haptics.tap()
                player.play(tracks: model.tracks, startingAt: 0, title: playlist.displayName)
            } label: {
                Label("Play", systemImage: "play.fill")
                    .frame(maxWidth: .infinity)
            }
            .glassButtonStyle(prominent: true)
            .disabled(model.tracks.isEmpty)
            .opacity(model.tracks.isEmpty ? 0.5 : 1)
            .accessibilityHint("Plays this \(playlist.kindLabel.lowercased()) from the top.")

            GlassCircleButton(
                systemImage: "shuffle",
                label: "Shuffle \(playlist.displayName)",
                size: 50,
                tint: Theme.controlTint
            ) {
                guard !model.tracks.isEmpty else { return }
                if !player.isShuffled { player.toggleShuffle() }
                player.play(
                    tracks: model.tracks,
                    startingAt: Int.random(in: 0..<model.tracks.count),
                    title: playlist.displayName
                )
            }
            .disabled(model.tracks.isEmpty)
            .opacity(model.tracks.isEmpty ? 0.5 : 1)
        }
        .frame(maxWidth: 420)
    }

    // MARK: - Tracks

    @ViewBuilder
    private var content: some View {
        if model.isLoading && model.tracks.isEmpty {
            GlassCard {
                HStack(spacing: 14) {
                    ProgressView().tint(Theme.accent)
                    Text("Loading tracks…")
                        .font(Theme.rounded(.headline, weight: .semibold))
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, Theme.pagePadding)
            .accessibilityElement(children: .combine)
        } else if let error = model.errorMessage, model.tracks.isEmpty {
            EmptyStateView(
                systemImage: "wifi.slash",
                title: "Can't load this \(playlist.kindLabel.lowercased())",
                message: error,
                actionTitle: "Try again"
            ) {
                Task { await model.load(force: true) }
            }
            .padding(.horizontal, Theme.pagePadding)
        } else if model.tracks.isEmpty {
            EmptyStateView(
                systemImage: playlist.isAlbum ? "square.stack" : "music.note.list",
                title: "No playable tracks",
                message: "This \(playlist.kindLabel.lowercased()) has no streamable tracks in the catalog right now.",
                actionTitle: "Refresh"
            ) {
                Task { await model.load(force: true) }
            }
            .padding(.horizontal, Theme.pagePadding)
        } else {
            GlassCard(padding: 8) {
                LazyVStack(spacing: 0) {
                    ForEach(Array(model.tracks.enumerated()), id: \.offset) { index, track in
                        TrackRow(
                            track: track,
                            contextTracks: model.tracks,
                            index: index,
                            contextTitle: playlist.displayName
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

@MainActor
private struct CatalogPlaylistPreviewHost: View {
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore

    init() {
        let library = PreviewData.library()
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: PreviewData.player(library: library))
    }

    var body: some View {
        NavigationStack {
            CatalogPlaylistDetailView(
                playlist: PreviewData.playlists.first(where: \.isAlbum) ?? PreviewData.playlists[0],
                model: .preview()
            )
            .appDestinations()
        }
        .environmentObject(library)
        .environmentObject(player)
        .tint(Theme.accent)
    }
}

#Preview("Album Detail") {
    CatalogPlaylistPreviewHost()
}
