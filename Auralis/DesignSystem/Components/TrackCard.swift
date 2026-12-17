import SwiftUI

/// Square cover card for horizontal shelves. Tapping plays the track.
struct TrackCard: View {
    let track: Track
    var isCurrent: Bool = false
    var isPlaying: Bool = false
    let onPlay: () -> Void

    var body: some View {
        Button(action: onPlay) {
            VStack(alignment: .leading, spacing: 10) {
                ZStack(alignment: .bottomTrailing) {
                    ArtworkView(urls: track.artworkURLs, cornerRadius: 22, symbol: "music.note")
                        .frame(width: 156, height: 156)

                    Image(systemName: isCurrent && isPlaying ? "waveform" : "play.fill")
                        .font(.system(size: 13, weight: .bold))
                        .foregroundStyle(.white)
                        .frame(width: 36, height: 36)
                        .glassSurface(shape: Circle(), tint: isCurrent ? Theme.controlTint : nil)
                        .padding(8)
                        .accessibilityHidden(true)
                }

                VStack(alignment: .leading, spacing: 2) {
                    Text(track.displayTitle)
                        .font(Theme.rounded(.subheadline, weight: .semibold))
                        .foregroundStyle(isCurrent ? Theme.accent : Color.primary)
                        .lineLimit(2)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(track.artistName)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                .frame(width: 156, alignment: .leading)
            }
        }
        .buttonStyle(PressableButtonStyle())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(track.displayTitle), by \(track.artistName)")
        .accessibilityValue(isCurrent ? (isPlaying ? "Now playing" : "Paused") : "")
        .accessibilityHint(isCurrent ? "Double tap to pause or resume." : "Double tap to play.")
        .accessibilityAddTraits(isCurrent ? [.isSelected] : [])
    }
}

#Preview("Track Card") {
    HStack(alignment: .top, spacing: 16) {
        TrackCard(track: PreviewData.tracks[0], isCurrent: true, isPlaying: true, onPlay: {})
        TrackCard(track: PreviewData.tracks[1], onPlay: {})
    }
    .padding()
    .background(Color(.systemBackground))
}
