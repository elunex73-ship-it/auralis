import SwiftUI

/// Square cover card for an Audius playlist or album.
struct PlaylistCard: View {
    let playlist: CatalogPlaylist
    var width: CGFloat = 168

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            ZStack(alignment: .bottomLeading) {
                ArtworkView(
                    urls: playlist.artworkURLs,
                    cornerRadius: 24,
                    symbol: playlist.isAlbum ? "square.stack.fill" : "music.note.list"
                )
                .frame(width: width, height: width)

                Text(playlist.kindLabel.uppercased())
                    .font(.caption2.weight(.bold))
                    .tracking(0.8)
                    .foregroundStyle(.white)
                    .padding(.horizontal, 9)
                    .padding(.vertical, 5)
                    .glassCapsule(tint: Color.black.opacity(0.32))
                    .padding(10)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(playlist.displayName)
                    .font(Theme.rounded(.subheadline, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
                Text(playlist.ownerName)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
            .frame(width: width, alignment: .leading)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(playlist.kindLabel): \(playlist.displayName), by \(playlist.ownerName)")
        .accessibilityHint("Double tap to open.")
        .accessibilityAddTraits(.isButton)
    }
}

#Preview("Playlist Card") {
    HStack(alignment: .top, spacing: 16) {
        PlaylistCard(playlist: PreviewData.playlists[0])
        PlaylistCard(playlist: PreviewData.playlists.first(where: { $0.isAlbum }) ?? PreviewData.playlists[0])
    }
    .padding()
    .background(Color(.systemBackground))
}
