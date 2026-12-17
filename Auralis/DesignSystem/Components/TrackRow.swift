import SwiftUI

/// Standard song row used in lists, search results, albums, and playlists.
/// It reads the shared player and library stores so every list behaves alike.
struct TrackRow: View {
    let track: Track
    let contextTracks: [Track]
    let index: Int
    let contextTitle: String
    var onRemove: (() -> Void)? = nil

    @EnvironmentObject private var player: PlayerStore
    @EnvironmentObject private var library: LibraryStore

    @State private var showAddToPlaylist = false
    @State private var showCredits = false
    @State private var artistToShow: Artist?

    private var isCurrent: Bool {
        player.currentTrack?.id == track.id
    }

    private var isFavorite: Bool {
        library.isFavorite(track.id)
    }

    var body: some View {
        HStack(alignment: .center, spacing: 8) {
            Button(action: primaryAction) {
                HStack(spacing: 12) {
                    ZStack {
                        ArtworkView(urls: track.artworkURLs, cornerRadius: 12, symbol: "music.note")
                            .frame(width: 52, height: 52)

                        if isCurrent {
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.black.opacity(0.44))
                                .frame(width: 52, height: 52)
                            Image(systemName: player.isPlaying ? "waveform" : "play.fill")
                                .font(.system(size: 16, weight: .bold))
                                .foregroundStyle(.white)
                        }
                    }
                    .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 3) {
                        Text(track.displayTitle)
                            .font(Theme.rounded(.body, weight: .semibold))
                            .foregroundStyle(isCurrent ? Theme.accent : Color.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(track.artistName)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(track.displayTitle), by \(track.artistName)")
            .accessibilityValue(isCurrent ? (player.isPlaying ? "Now playing" : "Paused") : "")
            .accessibilityHint(playHint)
            .accessibilityAddTraits(isCurrent ? [.isSelected] : [])

            Text(TimeFormat.string(from: track.duration))
                .font(.caption.monospacedDigit())
                .foregroundStyle(.secondary)
                .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                .accessibilityHidden(true)

            Menu {
                menuContent
            } label: {
                Image(systemName: "ellipsis")
                    .font(.system(size: 16, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .frame(width: 34, height: 44)
                    .contentShape(Rectangle())
            }
            .accessibilityLabel("More options for \(track.displayTitle)")
        }
        .padding(.vertical, 4)
        .sheet(isPresented: $showAddToPlaylist) {
            AddToPlaylistSheet(track: track)
        }
        .sheet(isPresented: $showCredits) {
            CreditsSheet(track: track)
        }
        .sheet(item: $artistToShow) { artist in
            ArtistSheet(artist: artist)
        }
    }

    private var playHint: String {
        if isCurrent {
            return player.isPlaying
                ? "Double tap to pause. More options are in the next control."
                : "Double tap to resume. More options are in the next control."
        }
        return "Double tap to play. More options are in the next control."
    }

    private func primaryAction() {
        if isCurrent {
            player.togglePlayPause()
            return
        }
        let tracks = contextTracks.isEmpty ? [track] : contextTracks
        let start = contextTracks.isEmpty ? 0 : min(max(index, 0), tracks.count - 1)
        Haptics.tap()
        player.play(tracks: tracks, startingAt: start, title: contextTitle)
    }

    @ViewBuilder
    private var menuContent: some View {
        Button {
            player.playNext(track)
            Haptics.soft()
        } label: {
            Label("Play Next", systemImage: "arrow.right.to.line")
        }

        Button {
            player.addToQueue(track)
            Haptics.soft()
        } label: {
            Label("Add to Queue", systemImage: "text.badge.plus")
        }

        Button {
            showAddToPlaylist = true
        } label: {
            Label("Add to Playlist", systemImage: "music.note.list")
        }

        Button {
            let added = library.toggleFavorite(track)
            if added { Haptics.success() } else { Haptics.soft() }
        } label: {
            Label(isFavorite ? "Remove from Favorites" : "Add to Favorites",
                  systemImage: isFavorite ? "heart.slash" : "heart")
        }

        Divider()

        Button {
            artistToShow = track.artistSummary
        } label: {
            Label("Go to Artist", systemImage: "person.crop.circle")
        }

        Button {
            showCredits = true
        } label: {
            Label("Credits & Source", systemImage: "info.circle")
        }

        if let onRemove {
            Divider()
            Button(role: .destructive) {
                onRemove()
            } label: {
                Label("Remove from Playlist", systemImage: "minus.circle")
            }
        }
    }
}

private struct TrackRowPreviewHost: View {
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore

    init() {
        let library = PreviewData.library()
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: PreviewData.player(library: library))
    }

    var body: some View {
        VStack(spacing: 0) {
            TrackRow(
                track: PreviewData.tracks[0],
                contextTracks: PreviewData.tracks,
                index: 0,
                contextTitle: "Trending this week"
            )
            Divider()
            TrackRow(
                track: PreviewData.tracks[1],
                contextTracks: PreviewData.tracks,
                index: 1,
                contextTitle: "Trending this week"
            )
        }
        .padding(.horizontal)
        .environmentObject(player)
        .environmentObject(library)
        .tint(Theme.accent)
    }
}

#Preview("Track Row") {
    TrackRowPreviewHost()
        .background(Color(.systemBackground))
}
