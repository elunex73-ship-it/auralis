import SwiftUI

@MainActor
struct LocalPlaylistDetailView: View {
    let playlistID: UUID

    @EnvironmentObject private var library: LibraryStore
    @EnvironmentObject private var player: PlayerStore
    @Environment(\.dismiss) private var dismiss

    @State private var showDeleteConfirm = false
    @State private var editingPlaylist: UserPlaylist?

    private var playlist: UserPlaylist? {
        library.playlist(withID: playlistID)
    }

    var body: some View {
        ZStack {
            AmbientBackground(palette: player.palette)

            if let playlist {
                content(for: playlist)
            } else {
                ScrollView {
                    EmptyStateView(
                        systemImage: "music.note.list",
                        title: "Playlist not found",
                        message: "This playlist was removed from your library."
                    )
                    .padding(.top, 40)
                    .padding(.horizontal, Theme.pagePadding)
                }
            }
        }
        .navigationTitle(playlist?.displayName ?? "Playlist")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                if let playlist {
                    Menu {
                        Button {
                            editingPlaylist = playlist
                        } label: {
                            Label("Rename Playlist", systemImage: "pencil")
                        }

                        Divider()

                        Button(role: .destructive) {
                            showDeleteConfirm = true
                        } label: {
                            Label("Delete Playlist", systemImage: "trash")
                        }
                    } label: {
                        Image(systemName: "ellipsis.circle")
                    }
                    .accessibilityLabel("Playlist options")
                }
            }
        }
        .sheet(item: $editingPlaylist) { playlist in
            PlaylistEditorSheet(playlist: playlist)
        }
        .confirmationDialog(
            "Delete “\(playlist?.displayName ?? "playlist")”?",
            isPresented: $showDeleteConfirm,
            titleVisibility: .visible
        ) {
            Button("Delete Playlist", role: .destructive) {
                Haptics.warning()
                library.deletePlaylist(id: playlistID)
                dismiss()
            }
            Button("Cancel", role: .cancel) {}
        } message: {
            Text("This removes the playlist from this device. The songs stay in the catalog.")
        }
    }

    // MARK: - Content

    private func content(for playlist: UserPlaylist) -> some View {
        let tracks = playlist.tracks
        return ScrollView {
            LazyVStack(alignment: .leading, spacing: 20) {
                header(for: playlist)
                    .padding(.horizontal, Theme.pagePadding)

                if tracks.isEmpty {
                    EmptyStateView(
                        systemImage: "plus.circle",
                        title: "No songs yet",
                        message: "Open any song's more options menu and choose Add to Playlist to bring it here."
                    )
                    .padding(.horizontal, Theme.pagePadding)
                } else {
                    GlassCard(padding: 8) {
                        LazyVStack(spacing: 0) {
                            ForEach(Array(tracks.enumerated()), id: \.element.id) { index, track in
                                TrackRow(
                                    track: track,
                                    contextTracks: tracks,
                                    index: index,
                                    contextTitle: playlist.displayName,
                                    onRemove: {
                                        Haptics.soft()
                                        library.remove(trackID: track.id, from: playlistID)
                                    }
                                )
                                if index < tracks.count - 1 {
                                    Divider()
                                        .padding(.leading, 64)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, Theme.pagePadding)
                }
            }
            .padding(.top, 8)
            .padding(.bottom, 32)
        }
    }

    private func header(for playlist: UserPlaylist) -> some View {
        let tracks = playlist.tracks
        let count = tracks.count
        let countLabel = count == 1 ? "1 track" : "\(count) tracks"
        let summary = count > 0
            ? "\(countLabel)  ·  \(TimeFormat.totalDuration(playlist.totalDuration))"
            : countLabel

        return VStack(spacing: 14) {
            MosaicArtworkView(
                artworkURLs: tracks.prefix(4).map(\.artworkURLs),
                cornerRadius: 28
            )
            .frame(width: 220, height: 220)
            .overlay {
                if tracks.isEmpty {
                    ZStack {
                        RoundedRectangle(cornerRadius: 28, style: .continuous)
                            .fill(Color.black.opacity(0.18))
                        Image(systemName: "music.note.list")
                            .font(.system(size: 52, weight: .semibold))
                            .foregroundStyle(.white.opacity(0.92))
                    }
                }
            }
            .overlay {
                RoundedRectangle(cornerRadius: 28, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.24), radius: 22, x: 0, y: 12)
            .accessibilityHidden(true)

            VStack(spacing: 6) {
                Text("PLAYLIST")
                    .font(.caption.weight(.bold))
                    .tracking(1.4)
                    .foregroundStyle(Theme.accent)

                Text(playlist.displayName)
                    .font(Theme.rounded(.title, weight: .heavy))
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityAddTraits(.isHeader)

                Text(summary)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }

            if let notes = playlist.notes, !notes.isEmpty {
                Text(notes)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, 6)
            }

            if !tracks.isEmpty {
                HStack(spacing: 12) {
                    Button {
                        Haptics.tap()
                        player.play(tracks: tracks, startingAt: 0, title: playlist.displayName)
                    } label: {
                        Label("Play", systemImage: "play.fill")
                            .frame(maxWidth: .infinity)
                    }
                    .glassButtonStyle(prominent: true)
                    .accessibilityHint("Plays this playlist from the top.")

                    GlassCircleButton(
                        systemImage: "shuffle",
                        label: "Shuffle \(playlist.displayName)",
                        size: 50,
                        tint: Theme.controlTint
                    ) {
                        guard !tracks.isEmpty else { return }
                        if !player.isShuffled { player.toggleShuffle() }
                        player.play(
                            tracks: tracks,
                            startingAt: Int.random(in: 0..<tracks.count),
                            title: playlist.displayName
                        )
                    }
                }
                .frame(maxWidth: 420)
                .padding(.top, 2)
            }
        }
        .frame(maxWidth: .infinity)
    }
}

#Preview("Local Playlist") {
    PreviewShell { library, _ in
        NavigationStack {
            if let playlist = library.playlists.first {
                LocalPlaylistDetailView(playlistID: playlist.id)
                    .appDestinations()
            }
        }
    }
}
