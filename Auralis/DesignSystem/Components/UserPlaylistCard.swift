import SwiftUI

/// Cover card for a playlist saved on this device. Shows a 2x2 mosaic of
/// the first four songs.
struct UserPlaylistCard: View {
    let playlist: UserPlaylist
    var width: CGFloat = 168

    private var subtitle: String {
        let count = playlist.tracks.count
        if count == 0 { return "Empty playlist" }
        let trackLabel = count == 1 ? "1 track" : "\(count) tracks"
        return "\(trackLabel)  ·  \(TimeFormat.totalDuration(playlist.totalDuration))"
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .bottomLeading) {
                MosaicArtworkView(
                    artworkURLs: playlist.tracks.prefix(4).map(\.artworkURLs),
                    cornerRadius: 24
                )
                .frame(width: width, height: width)

                if playlist.tracks.isEmpty {
                    Image(systemName: "music.note.list")
                        .font(.system(size: 34, weight: .semibold))
                        .foregroundStyle(.white.opacity(0.9))
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                        .accessibilityHidden(true)
                }
            }
            .frame(width: width, height: width)
            .overlay {
                RoundedRectangle(cornerRadius: 24, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.16), lineWidth: 1)
            }
            .shadow(color: Color.black.opacity(0.18), radius: 14, x: 0, y: 8)

            VStack(alignment: .leading, spacing: 2) {
                Text(playlist.displayName)
                    .font(Theme.rounded(.subheadline, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: width, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playlist: \(playlist.displayName), \(subtitle)")
        .accessibilityHint("Double tap to open.")
        .accessibilityAddTraits(.isButton)
    }
}

#Preview("User Playlist Card") {
    HStack(alignment: .top, spacing: 16) {
        UserPlaylistCard(
            playlist: UserPlaylist(name: "Late Night Drive", tracks: Array(PreviewData.tracks.prefix(4)))
        )
        UserPlaylistCard(playlist: UserPlaylist(name: "Empty Ideas"))
    }
    .padding()
    .background(Color(.systemBackground))
}
