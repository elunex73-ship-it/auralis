import SwiftUI

/// Large glass card for the top artist result, labeled "Best match".
/// Shows MusicBrainz disambiguation details and any Audius stats.
struct BestMatchArtistCard: View {
    let artist: Artist

    var body: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 14) {
                HStack(alignment: .center, spacing: 14) {
                    ArtworkView(urls: artist.avatarURLs, cornerRadius: 30, symbol: "person.fill")
                        .frame(width: 76, height: 76)
                        .clipShape(Circle())
                        .overlay(Circle().strokeBorder(Color.white.opacity(0.30), lineWidth: 1))
                        .accessibilityHidden(true)

                    VStack(alignment: .leading, spacing: 4) {
                        Label("Best match", systemImage: "sparkles")
                            .font(.caption.weight(.bold))
                            .foregroundStyle(Theme.accent)
                        Text(artist.displayName)
                            .font(Theme.rounded(.title2, weight: .bold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)

                        if let line = artist.disambiguationLine {
                            Text(line)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(3)
                                .multilineTextAlignment(.leading)
                                .fixedSize(horizontal: false, vertical: true)
                        } else if let handle = artist.handleLabel {
                            Text(handle)
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                    }

                    Spacer(minLength: 0)

                    Image(systemName: "chevron.right")
                        .font(.system(size: 14, weight: .bold))
                        .foregroundStyle(.tertiary)
                        .accessibilityHidden(true)
                }

                if !facts.isEmpty {
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            ForEach(Array(facts.enumerated()), id: \.offset) { _, fact in
                                Text(fact)
                                    .font(.caption.weight(.semibold))
                                    .foregroundStyle(.secondary)
                                    .lineLimit(1)
                                    .padding(.horizontal, 10)
                                    .padding(.vertical, 5)
                                    .glassCapsule()
                            }
                        }
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityHint("Double tap to open the artist page.")
        .accessibilityAddTraits(.isButton)
    }

    private var facts: [String] {
        var items: [String] = []
        if let followers = artist.followerCount, followers > 0 {
            items.append("\(TimeFormat.compactCount(followers)) followers")
        }
        if let tracks = artist.trackCount, tracks > 0 {
            items.append("\(tracks) tracks")
        }
        if let genres = artist.genres, let first = genres.first {
            items.append(first)
        }
        return Array(items.prefix(3))
    }

    private var accessibilityText: String {
        var parts = ["Best match", artist.displayName]
        if let line = artist.disambiguationLine { parts.append(line) }
        parts.append(contentsOf: facts)
        return parts.joined(separator: ". ")
    }
}

/// Compact row for other artists with the same name. Shows country, years and
/// genres from MusicBrainz so namesakes are easy to tell apart.
struct ArtistDisambiguationRow: View {
    let artist: Artist

    var body: some View {
        HStack(spacing: 12) {
            ArtworkView(urls: artist.avatarURLs, cornerRadius: 24, symbol: "person.fill")
                .frame(width: 48, height: 48)
                .clipShape(Circle())
                .overlay(Circle().strokeBorder(Color.white.opacity(0.22), lineWidth: 1))
                .accessibilityHidden(true)

            VStack(alignment: .leading, spacing: 2) {
                Text(artist.displayName)
                    .font(Theme.rounded(.subheadline, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                Text(subtitle)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.tertiary)
                .accessibilityHidden(true)
        }
        .padding(14)
        .contentShape(Rectangle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(artist.displayName). \(subtitle)")
        .accessibilityHint("Double tap to open the artist page.")
        .accessibilityAddTraits(.isButton)
    }

    private var subtitle: String {
        if let line = artist.disambiguationLine { return line }
        if let followers = artist.followerCount {
            return "\(TimeFormat.compactCount(followers)) followers on Audius"
        }
        return "Artist"
    }
}

#Preview("Artist Match Cards") {
    VStack(alignment: .leading, spacing: 14) {
        BestMatchArtistCard(artist: PreviewData.artist)
        GlassCard(padding: 0) {
            ArtistDisambiguationRow(artist: PreviewData.artist)
        }
    }
    .padding()
    .background(Color(.systemBackground))
}
