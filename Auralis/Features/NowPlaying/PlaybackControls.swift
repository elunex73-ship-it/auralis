import SwiftUI
import UIKit

/// Repeat, Previous, Play/Pause, Next, and Shuffle. On iOS 26 the controls
/// live inside a `GlassEffectContainer` so their glass shapes sample and
/// blend together. Earlier versions keep the same layout with material glass.
struct NowPlayingTransportControls: View {
    @EnvironmentObject private var player: PlayerStore

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 16) {
                controls
            }
        } else {
            controls
        }
    }

    private var controls: some View {
        HStack(spacing: 0) {
            Button {
                Haptics.selection()
                player.cycleRepeat()
            } label: {
                Image(systemName: player.repeatMode.systemImage)
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(player.repeatMode == .off ? Color.primary.opacity(0.72) : Theme.accent)
                    .frame(width: 46, height: 46)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Repeat")
            .accessibilityValue(player.repeatMode.label)
            .accessibilityHint("Double tap to change repeat mode.")
            .accessibilityAddTraits(player.repeatMode == .off ? [] : [.isSelected])

            Spacer(minLength: 0)

            Button {
                Haptics.tap()
                player.previous()
            } label: {
                Image(systemName: "backward.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 54, height: 54)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .accessibilityLabel("Previous track")
            .accessibilityHint("Restarts the song, or plays the previous one.")

            Spacer(minLength: 0)

            playPauseButton

            Spacer(minLength: 0)

            Button {
                Haptics.tap()
                player.next()
            } label: {
                Image(systemName: "forward.fill")
                    .font(.system(size: 26, weight: .semibold))
                    .foregroundStyle(player.canGoNext ? Color.primary : Color.primary.opacity(0.35))
                    .frame(width: 54, height: 54)
                    .contentShape(Rectangle())
            }
            .buttonStyle(PressableButtonStyle())
            .disabled(!player.canGoNext)
            .accessibilityLabel("Next track")

            Spacer(minLength: 0)

            Button {
                Haptics.selection()
                player.toggleShuffle()
            } label: {
                Image(systemName: "shuffle")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(player.isShuffled ? Theme.accent : Color.primary.opacity(0.72))
                    .frame(width: 46, height: 46)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Shuffle")
            .accessibilityValue(player.isShuffled ? "On" : "Off")
            .accessibilityAddTraits(player.isShuffled ? [.isSelected] : [])
        }
        .frame(maxWidth: 420)
    }

    private var playPauseButton: some View {
        Button {
            Haptics.tap()
            player.togglePlayPause()
        } label: {
            ZStack {
                if player.isLoading {
                    ProgressView()
                        .progressViewStyle(.circular)
                        .tint(.white)
                } else {
                    Image(systemName: player.isPlaying ? "pause.fill" : "play.fill")
                        .font(.system(size: 28, weight: .bold))
                        .foregroundStyle(.white)
                        .offset(x: player.isPlaying ? 0 : 2)
                }
            }
            .frame(width: 76, height: 76)
            .contentShape(Circle())
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.93))
        .glassSurface(shape: Circle(), tint: Theme.controlTint, interactive: true)
        .accessibilityLabel(player.isPlaying ? "Pause" : "Play")
        .accessibilityValue(player.isLoading ? "Loading" : (player.isPlaying ? "Playing" : "Paused"))
        .accessibilityHint("Double tap to \(player.isPlaying ? "pause" : "resume") playback.")
    }
}

/// Favorite, Add to Playlist, AirPlay, Lyrics, and Credits. `AirPlayRoutePicker`
/// uses the system route picker, so audio routing needs no extra permission.
struct NowPlayingUtilityBar: View {
    let track: Track
    let onAddToPlaylist: () -> Void
    let onShowLyrics: () -> Void
    let onShowCredits: () -> Void

    @EnvironmentObject private var library: LibraryStore

    private var isFavorite: Bool {
        library.isFavorite(track.id)
    }

    var body: some View {
        if #available(iOS 26.0, *) {
            GlassEffectContainer(spacing: 10) {
                utilityButtons
            }
        } else {
            utilityButtons
        }
    }

    private var utilityButtons: some View {
        HStack(spacing: 10) {
            Button {
                let added = library.toggleFavorite(track)
                if added { Haptics.success() } else { Haptics.soft() }
            } label: {
                Image(systemName: isFavorite ? "heart.fill" : "heart")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(isFavorite ? Theme.accent : Color.primary)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
            .glassSurface(shape: Circle(), interactive: true)
            .accessibilityLabel(isFavorite ? "Remove from Favorites" : "Add to Favorites")
            .accessibilityAddTraits(isFavorite ? [.isSelected] : [])

            Button {
                Haptics.tap()
                onAddToPlaylist()
            } label: {
                Image(systemName: "text.badge.plus")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
            .glassSurface(shape: Circle(), interactive: true)
            .accessibilityLabel("Add to Playlist")

            AirPlayRoutePicker(tint: .label)
                .frame(width: 44, height: 44)
                .glassSurface(shape: Circle(), interactive: true)
                .accessibilityLabel("AirPlay audio output")

            Button {
                Haptics.tap()
                onShowLyrics()
            } label: {
                Image(systemName: "quote.bubble")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
            .glassSurface(shape: Circle(), interactive: true)
            .accessibilityLabel("Lyrics")
            .accessibilityHint("Shows synced lyrics for this song.")

            Button {
                Haptics.tap()
                onShowCredits()
            } label: {
                Image(systemName: "info.circle")
                    .font(.system(size: 18, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
            .glassSurface(shape: Circle(), interactive: true)
            .accessibilityLabel("Credits and source")
            .accessibilityHint("Shows where this song comes from and how to share it.")
        }
    }
}

#Preview("Transport Controls") {
    PreviewShell { _, _ in
        NowPlayingTransportControls()
            .padding()
            .background(Color(.systemBackground))
    }
}

#Preview("Utility Bar") {
    PreviewShell { _, _ in
        NowPlayingUtilityBar(
            track: PreviewData.tracks[0],
            onAddToPlaylist: {},
            onShowLyrics: {},
            onShowCredits: {}
        )
        .padding()
        .background(Color(.systemBackground))
    }
}
