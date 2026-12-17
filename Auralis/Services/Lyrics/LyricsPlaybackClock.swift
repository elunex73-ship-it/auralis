import Combine
import Foundation
import QuartzCore

/// Smooth playback clock for lyric highlighting. A CADisplayLink ticks on the
/// main run loop while audio plays. The clock anchors to the player's real
/// position and interpolates between the player's coarse (about 4 Hz) time
/// updates, so highlighting moves every frame without jumping. Pause, resume,
/// seek and track changes re-anchor immediately.
@MainActor
final class LyricsPlaybackClock: NSObject, ObservableObject {
    @Published private(set) var time: TimeInterval = 0

    private var displayLink: CADisplayLink?
    private var anchorPlayerTime: TimeInterval = 0
    private var anchorHostTime: CFTimeInterval = 0
    private var lastIsPlaying = false
    private var lastSeekRevision = 0
    private var lastTrackID: String?

    /// Difference between the interpolated clock and a coarse player update
    /// that forces a re-anchor. Keeps small timing jitter from causing jumps.
    private let driftThreshold: TimeInterval = 0.35

    func start() {
        startDisplayLinkIfNeeded()
    }

    func stop() {
        displayLink?.invalidate()
        displayLink = nil
    }

    /// Call whenever the player's position, play state, seek counter or track
    /// changes. Coarse position updates are ignored while the clock is in sync.
    func sync(
        playerPosition: TimeInterval,
        isPlaying: Bool,
        seekRevision: Int,
        trackID: String?
    ) {
        let now = CACurrentMediaTime()
        let position = playerPosition.isFinite ? max(0, playerPosition) : 0
        let wasPlaying = lastIsPlaying
        let trackChanged = trackID != lastTrackID
        let seekChanged = seekRevision != lastSeekRevision
        let playStateChanged = isPlaying != lastIsPlaying

        lastTrackID = trackID
        lastSeekRevision = seekRevision
        lastIsPlaying = isPlaying

        if !isPlaying {
            // When pausing, keep the smoother interpolated time if the player's
            // published position is only a little behind. A seek or track
            // change always uses the player's exact position.
            let useInterpolated = wasPlaying && !trackChanged && !seekChanged
                && abs(position - time) < 0.75
            let settled = useInterpolated ? time : position
            anchorPlayerTime = settled
            anchorHostTime = now
            if time != settled { time = settled }
            stop()
            return
        }

        if trackChanged || seekChanged || playStateChanged || displayLink == nil {
            anchorPlayerTime = position
            anchorHostTime = now
            if time != position { time = position }
            startDisplayLinkIfNeeded()
            return
        }

        let expected = anchorPlayerTime + (now - anchorHostTime)
        if abs(expected - position) > driftThreshold {
            anchorPlayerTime = position
            anchorHostTime = now
            if time != position { time = position }
        }
        startDisplayLinkIfNeeded()
    }

    private func startDisplayLinkIfNeeded() {
        if let displayLink {
            if displayLink.isPaused { displayLink.isPaused = false }
            return
        }
        let link = CADisplayLink(target: self, selector: #selector(handleFrame(_:)))
        link.preferredFrameRateRange = CAFrameRateRange(minimum: 30, maximum: 120, preferred: 60)
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    @objc private func handleFrame(_ link: CADisplayLink) {
        guard lastIsPlaying else { return }
        let now = CACurrentMediaTime()
        let newTime = anchorPlayerTime + (now - anchorHostTime)
        if newTime != time {
            time = newTime
        }
    }
}
