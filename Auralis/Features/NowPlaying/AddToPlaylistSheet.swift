import SwiftUI

/// Lets the listener add a song to any local playlist, or create a new one.
/// The song can belong to several playlists at once.
struct AddToPlaylistSheet: View {
    let track: Track

    @EnvironmentObject private var library: LibraryStore
    @Environment(\.dismiss) private var dismiss

    @State private var showNewPlaylist = false

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground(palette: Theme.ambientPalette)

                ScrollView {
                    VStack(alignment: .leading, spacing: 18) {
                        trackSummary

                        if library.playlistsByRecentUpdate.isEmpty {
                            EmptyStateView(
                                systemImage: "music.note.list",
                                title: "No playlists yet",
                                message: "Create a playlist and this song will be added right away.",
                                actionTitle: "Create playlist"
                            ) {
                                Haptics.tap()
                                showNewPlaylist = true
                            }
                        } else {
                            playlistList
                            Button {
                                Haptics.tap()
                                showNewPlaylist = true
                            } label: {
                                Label("New playlist", systemImage: "plus")
                                    .frame(maxWidth: .infinity)
                            }
                            .glassButtonStyle()
                        }
                    }
                    .padding(Theme.pagePadding)
                    .padding(.bottom, 12)
                }
            }
            .navigationTitle("Add to Playlist")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .sheet(isPresented: $showNewPlaylist) {
            PlaylistEditorSheet(onCreated: { playlist in
                _ = library.add(track, to: playlist.id)
                Haptics.success()
            })
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var trackSummary: some View {
        HStack(spacing: 12) {
            ArtworkView(urls: track.artworkURLs, cornerRadius: 14, symbol: "music.note")
                .frame(width: 56, height: 56)
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(track.displayTitle)
                    .font(Theme.rounded(.body, weight: .semibold))
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                Text(track.artistName)
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Spacer(minLength: 0)
        }
        .padding(12)
        .glassSurface(cornerRadius: 22)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Song: \(track.displayTitle), by \(track.artistName)")
    }

    private var playlistList: some View {
        let playlists = library.playlistsByRecentUpdate
        return GlassCard(padding: 8) {
            LazyVStack(spacing: 0) {
                ForEach(Array(playlists.enumerated()), id: \.element.id) { index, playlist in
                    playlistRow(playlist)
                    if index < playlists.count - 1 {
                        Divider()
                            .padding(.leading, 68)
                    }
                }
            }
        }
    }

    private func playlistRow(_ playlist: UserPlaylist) -> some View {
        let contains = library.contains(trackID: track.id, in: playlist.id)
        let countLabel: String = {
            let count = playlist.tracks.count
            if count == 0 { return "Empty playlist" }
            return count == 1 ? "1 track" : "\(count) tracks"
        }()

        return Button {
            let added = library.toggle(track, in: playlist.id)
            if added { Haptics.success() } else { Haptics.soft() }
        } label: {
            HStack(spacing: 12) {
                MosaicArtworkView(
                    artworkURLs: playlist.tracks.prefix(4).map(\.artworkURLs),
                    cornerRadius: 12
                )
                .frame(width: 50, height: 50)

                VStack(alignment: .leading, spacing: 2) {
                    Text(playlist.displayName)
                        .font(Theme.rounded(.body, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                    Text(countLabel)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }

                Spacer(minLength: 8)

                Image(systemName: contains ? "checkmark.circle.fill" : "plus.circle")
                    .font(.system(size: 22, weight: .semibold))
                    .foregroundStyle(contains ? Theme.accent : Color.secondary)
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 8)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(playlist.displayName), \(contains ? "added" : "not added")")
        .accessibilityHint(contains ? "Double tap to remove this song from the playlist." : "Double tap to add this song to the playlist.")
        .accessibilityAddTraits(contains ? [.isSelected] : [])
    }
}

#Preview("Add to Playlist") {
    PreviewShell { _, _ in
        AddToPlaylistSheet(track: PreviewData.tracks[0])
    }
}
