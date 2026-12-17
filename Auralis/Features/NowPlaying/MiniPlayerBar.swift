import SwiftUI

enum NowPlayingTransition {
    static let artworkID = "auralis.nowPlaying.artwork"
    static let spring = Animation.spring(response: 0.55, dampingFraction: 0.86)
}

/// Compact player shown above the tab bar. On iOS 26 it lives inside the
/// native `.tabViewBottomAccessory`; on earlier versions the shell adds the
/// glass card around it. Tapping the artwork or text expands Now Playing.
struct MiniPlayerBar: View {
    let namespace: Namespace.ID
    let onExpand: () -> Void

    @EnvironmentObject private var player: PlayerStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if let track = player.currentTrack {
            HStack(spacing: 12) {
                Button {
                    Haptics.tap()
                    onExpand()
                } label: {
                    HStack(spacing: 12) {
                        artwork(for: track)

                        VStack(alignment: .leading, spacing: 2) {
                            Text(track.displayTitle)
                                .font(Theme.rounded(.subheadline, weight: .semibold))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Text(track.artistName)
                                .font(.caption)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel("Now playing: \(track.displayTitle), by \(track.artistName)")
                .accessibilityValue(player.isPlaying ? "Playing" : "Paused")
                .accessibilityHint("Double tap to open Now Playing.")

                Button {
                    Haptics.tap()
                    player.togglePlayPause()
                } label: {
                    Group {
                        if player.isLoading {
                            ProgressView()
                                .tint(Theme.accent)
                        } else {
                            Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                                .font(.system(size: 20, weight: .bold))
                                .foregroundStyle(Theme.accent)
                                .offset(x: player.isPlaying ? 0 : 1)
                        }
                    }
                    .frame(width: 44, height: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(PressableButtonStyle(pressedScale: 0.9))
                .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
                .accessibilityHint("Double tap to \(player.isPlaying ? "pause" : "resume") without opening Now Playing.")
            }
            .padding(.vertical, 2)
        }
    }

    @ViewBuilder
    private func artwork(for track: Track) -> some View {
        let base = ArtworkView(urls: track.artworkURLs, cornerRadius: 14, symbol: "music.note")
            .frame(width: 48, height: 48)
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .strokeBorder(Color.white.opacity(0.20), lineWidth: 0.8)
            }
            .shadow(color: Color.black.opacity(0.18), radius: 6, x: 0, y: 3)

        if reduceMotion {
            base
        } else {
            base.matchedGeometryEffect(id: NowPlayingTransition.artworkID, in: namespace)
        }
    }
}

private struct MiniPlayerPreviewHost: View {
    @Namespace private var namespace
    @StateObject private var library: LibraryStore
    @StateObject private var player: PlayerStore

    init() {
        let library = PreviewData.library()
        _library = StateObject(wrappedValue: library)
        _player = StateObject(wrappedValue: PreviewData.player(library: library))
    }

    var body: some View {
        VStack {
            Spacer()
            MiniPlayerBar(namespace: namespace, onExpand: {})
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .glassSurface(cornerRadius: 26)
                .padding(.horizontal, 14)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x24163C), Color(hex: 0x7A1F45)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .environmentObject(library)
        .environmentObject(player)
        .tint(Theme.accent)
    }
}

#Preview("Mini Player") {
    MiniPlayerPreviewHost()
}
