import SwiftUI

/// Attribution, catalog details, and sharing for the current song.
struct CreditsSheet: View {
    let track: Track

    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground(palette: Theme.ambientPalette)

                ScrollView {
                    VStack(spacing: 20) {
                        header
                        detailsCard
                        attribution
                        actionButtons
                    }
                    .padding(Theme.pagePadding)
                    .padding(.bottom, 16)
                }
            }
            .navigationTitle("Credits & Source")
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
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    private var header: some View {
        VStack(spacing: 10) {
            ArtworkView(urls: track.artworkURLs, cornerRadius: 24, symbol: "music.note")
                .frame(width: 132, height: 132)
                .shadow(color: Color.black.opacity(0.22), radius: 16, x: 0, y: 8)
                .accessibilityHidden(true)

            Text(track.displayTitle)
                .font(Theme.rounded(.title3, weight: .bold))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)

            Text(track.artistName)
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private var detailsCard: some View {
        GlassCard {
            VStack(spacing: 12) {
                creditRow(label: "Source", value: "Audius")
                Divider()
                if let genre = track.genre, !genre.isEmpty {
                    creditRow(label: "Genre", value: genre)
                    Divider()
                }
                creditRow(label: "Duration", value: TimeFormat.string(from: track.duration))
                Divider()
                creditRow(label: "Catalog ID", value: track.id)
            }
        }
    }

    private var attribution: some View {
        Text("Streamed from the Audius network. Auralis does not host, own, or sell this recording. Artists keep the rights to their work.")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 6)
    }

    @ViewBuilder
    private var actionButtons: some View {
        VStack(spacing: 12) {
            if let permalink = track.permalink {
                Link(destination: permalink) {
                    Label("Open on Audius", systemImage: "arrow.up.right.square")
                        .frame(maxWidth: .infinity)
                }
                .glassButtonStyle(prominent: true)
                .accessibilityHint("Opens this song's page on audius.co in your browser.")
            }

            ShareLink(
                item: track.permalink ?? track.streamURL,
                subject: Text(track.displayTitle),
                message: Text("Listen to \(track.displayTitle) by \(track.artistName) on Audius.")
            ) {
                Label("Share track", systemImage: "square.and.arrow.up")
                    .frame(maxWidth: .infinity)
            }
            .glassButtonStyle()
        }
        .frame(maxWidth: 420)
    }

    private func creditRow(label: String, value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .font(.subheadline.weight(.semibold))
                .multilineTextAlignment(.trailing)
                .textSelection(.enabled)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value)")
    }
}

#Preview("Credits & Source") {
    CreditsSheet(track: PreviewData.tracks[0])
}
