import SwiftUI

/// Compact artist tile with a round avatar. Used in the library's
/// followed-artist shelf.
struct ArtistChipCard: View {
    let artist: Artist
    var width: CGFloat = 104

    var body: some View {
        VStack(spacing: 8) {
            ArtworkView(urls: artist.avatarURLs, cornerRadius: width / 2, symbol: "person.fill")
                .frame(width: width, height: width)
                .clipShape(Circle())
                .overlay {
                    Circle().strokeBorder(Color.white.opacity(0.30), lineWidth: 1)
                }
                .shadow(color: Color.black.opacity(0.18), radius: 10, x: 0, y: 6)

            Text(artist.displayName)
                .font(Theme.rounded(.footnote, weight: .semibold))
                .foregroundStyle(.primary)
                .lineLimit(2)
                .multilineTextAlignment(.center)
                .frame(width: width)

            if let detail = shortDetail {
                Text(detail)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .frame(width: width)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("Double tap to open the artist page.")
        .accessibilityAddTraits(.isButton)
    }

    private var shortDetail: String? {
        if let line = artist.disambiguationLine { return line }
        if let followers = artist.followerCount, followers > 0 {
            return "\(TimeFormat.compactCount(followers)) followers"
        }
        return nil
    }

    private var accessibilityText: String {
        if let detail = shortDetail {
            return "Artist: \(artist.displayName), \(detail)"
        }
        return "Artist: \(artist.displayName)"
    }
}

#Preview("Artist Chip Card") {
    HStack(alignment: .top, spacing: 16) {
        ArtistChipCard(artist: PreviewData.artist)
        ArtistChipCard(artist: PreviewData.tracks[1].artistSummary)
        ArtistChipCard(artist: PreviewData.tracks[2].artistSummary)
    }
    .padding()
    .background(Color(.systemBackground))
}
