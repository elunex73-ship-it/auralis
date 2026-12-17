import MediaPlayer
import UIKit

/// Mirrors playback into the lock screen, Control Center, AirPlay picker,
/// and any connected CarPlay audio scene.
@MainActor
final class NowPlayingCoordinator {
    struct Handlers {
        var onPlay: () -> Void
        var onPause: () -> Void
        var onToggle: () -> Void
        var onNext: () -> Void
        var onPrevious: () -> Void
        var onSeek: (TimeInterval) -> Void
    }

    private var handlers: Handlers?
    private var commandTargets: [(command: MPRemoteCommand, token: Any)] = []

    /// Registers remote commands. Calling it again replaces the old targets.
    func bind(_ handlers: Handlers) {
        self.handlers = handlers
        clearTargets()

        let center = MPRemoteCommandCenter.shared()

        register(center.playCommand) { [weak self] in self?.handlers?.onPlay() }
        register(center.pauseCommand) { [weak self] in self?.handlers?.onPause() }
        register(center.togglePlayPauseCommand) { [weak self] in self?.handlers?.onToggle() }
        register(center.nextTrackCommand) { [weak self] in self?.handlers?.onNext() }
        register(center.previousTrackCommand) { [weak self] in self?.handlers?.onPrevious() }

        center.changePlaybackPositionCommand.isEnabled = true
        let seekToken = center.changePlaybackPositionCommand.addTarget { [weak self] event in
            guard let seekEvent = event as? MPChangePlaybackPositionCommandEvent else {
                return .commandFailed
            }
            let position = seekEvent.positionTime
            Task { @MainActor [weak self] in
                self?.handlers?.onSeek?(position)
            }
            return .success
        }
        commandTargets.append((center.changePlaybackPositionCommand, seekToken))

        // Commands this app does not offer stay disabled so CarPlay and the
        // lock screen do not show dead controls.
        center.skipForwardCommand.isEnabled = false
        center.skipBackwardCommand.isEnabled = false
        center.changePlaybackRateCommand.isEnabled = false
        center.ratingCommand.isEnabled = false
        center.likeCommand.isEnabled = false
        center.dislikeCommand.isEnabled = false
        center.bookmarkCommand.isEnabled = false
    }

    /// Updates metadata and the playback position the system should show.
    /// Call this on track changes, play/pause, and seeks; the system advances
    /// elapsed time itself between calls.
    func update(
        track: Track,
        elapsed: TimeInterval,
        duration: TimeInterval,
        isPlaying: Bool,
        artwork: UIImage?
    ) {
        var info: [String: Any] = [
            MPMediaItemPropertyTitle: track.displayTitle,
            MPMediaItemPropertyArtist: track.artistName,
            MPMediaItemPropertyAlbumTitle: track.genre ?? "Auralis",
            MPMediaItemPropertyPlaybackDuration: max(duration, 0),
            MPNowPlayingInfoPropertyElapsedPlaybackTime: max(elapsed, 0),
            MPNowPlayingInfoPropertyPlaybackRate: isPlaying ? 1.0 : 0.0,
            MPNowPlayingInfoPropertyDefaultPlaybackRate: 1.0,
            MPNowPlayingInfoPropertyMediaType: MPNowPlayingInfoMediaType.audio.rawValue,
            MPNowPlayingInfoPropertyIsLiveStream: false,
            MPNowPlayingInfoPropertyExternalContentIdentifier: track.id
        ]

        if let artwork {
            info[MPMediaItemPropertyArtwork] = MPMediaItemArtwork(boundsSize: artwork.size) { _ in artwork }
        }

        MPNowPlayingInfoCenter.default().nowPlayingInfo = info
        MPNowPlayingInfoCenter.default().playbackState = isPlaying ? .playing : .paused
    }

    func clear() {
        MPNowPlayingInfoCenter.default().nowPlayingInfo = nil
        MPNowPlayingInfoCenter.default().playbackState = .stopped
    }

    // MARK: - Private

    private func register(_ command: MPRemoteCommand, action: @escaping @MainActor @Sendable () -> Void) {
        command.isEnabled = true
        let token = command.addTarget { _ in
            Task { @MainActor in
                action()
            }
            return .success
        }
        commandTargets.append((command, token))
    }

    private func clearTargets() {
        for entry in commandTargets {
            entry.command.removeTarget(entry.token)
        }
        commandTargets.removeAll()
    }
}
