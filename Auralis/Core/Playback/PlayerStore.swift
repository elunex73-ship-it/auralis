import Combine
import Foundation
import UIKit

/// The playback view model. It owns the queue, talks to AVFoundation and the
/// system media controls, and persists enough state to resume after a launch.
@MainActor
final class PlayerStore: ObservableObject {
    @Published private(set) var queue = PlaybackQueue()
    @Published private(set) var isPlaying = false
    @Published private(set) var isLoading = false
    @Published private(set) var position: TimeInterval = 0
    /// Incremented on every explicit seek so the lyric clock can re-anchor
    /// even when the jump is smaller than its drift threshold.
    @Published private(set) var seekRevision = 0
    @Published private(set) var duration: TimeInterval = 0
    @Published private(set) var errorMessage: String?
    @Published private(set) var palette: ArtworkPalette = Theme.ambientPalette
    @Published private(set) var artwork: UIImage?

    private var audioService: AudioPlaybackService?
    private var nowPlayingCoordinator: NowPlayingCoordinator?
    private let library: LibraryStore
    private let stateURL: URL?

    private var hasLoadedCurrentItem = false
    private var hasBoundAudio = false
    private var lastPersistedSecond = -1
    private var artworkTask: Task<Void, Never>?

    private struct PlayerSnapshot: Codable, Sendable {
        var queue: PlaybackQueue
        var position: TimeInterval
    }

    private enum SessionLoadResult: Sendable {
        case missing
        case failed
        case decoded(PlayerSnapshot)
    }

    /// The audio engine is created lazily so app launch does not touch
    /// AVAudioSession or AVPlayer before the splash is on screen.
    private var audio: AudioPlaybackService {
        if let audioService = audioService { return audioService }
        let service = AudioPlaybackService()
        audioService = service
        bindAudio(to: service)
        hasBoundAudio = true
        return service
    }

    private var nowPlaying: NowPlayingCoordinator {
        if let nowPlayingCoordinator = nowPlayingCoordinator { return nowPlayingCoordinator }
        let coordinator = NowPlayingCoordinator()
        nowPlayingCoordinator = coordinator
        return coordinator
    }

    init(
        library: LibraryStore,
        audio: AudioPlaybackService? = nil,
        nowPlaying: NowPlayingCoordinator? = nil,
        stateURL: URL? = Persistence.playerStateURL(),
        loadImmediately: Bool = true
    ) {
        self.library = library
        self.audioService = audio
        self.nowPlayingCoordinator = nowPlaying
        self.stateURL = stateURL

        if loadImmediately {
            restoreState()
            bindAudio()
            bindRemoteCommands()
            if let track = queue.currentTrack {
                prepareRestoredTrack(track)
            }
        }
    }

    // MARK: - Startup

    /// Restores the saved queue and position off the main actor.
    func restoreSession() async -> String? {
        guard let stateURL = stateURL else { return nil }
        let result = await Task.detached(priority: .userInitiated) { () -> SessionLoadResult in
            guard let data = try? Data(contentsOf: stateURL) else { return .missing }
            do {
                let snapshot = try JSONDecoder().decode(PlayerSnapshot.self, from: data)
                return .decoded(snapshot)
            } catch {
                return .failed
            }
        }.value

        switch result {
        case .missing:
            return nil
        case .failed:
            return "Couldn't restore your last session. Starting fresh…"
        case .decoded(let snapshot):
            apply(snapshot)
            if let track = queue.currentTrack {
                prepareRestoredTrack(track, loadNetworkArtwork: false)
            }
            return nil
        }
    }

    /// Creates the audio engine, binds remote commands, and publishes the
    /// restored track to Now Playing.
    func prepareAudioEngine() async -> String? {
        await Task.yield()
        let service = audio
        bindRemoteCommands()
        updateNowPlaying()
        return service.isSessionConfigured ? nil : "Audio setup had a problem. Playback may be limited."
    }

    /// Loads artwork for the restored track from the disk cache only. If no
    /// cached copy exists, a network fetch starts in the background.
    func preloadCachedArtwork() async -> String? {
        guard let track = queue.currentTrack, !track.artworkURLs.isEmpty else { return nil }
        let trackID = track.id
        let urls = track.artworkURLs
        if let image = await ArtworkCache.shared.cachedImageFromDisk(for: urls),
           queue.currentTrack?.id == trackID {
            artwork = image
            palette = ArtworkPalette.extract(from: image)
            updateNowPlaying()
        } else if queue.currentTrack?.id == trackID {
            loadArtwork(for: track)
        }
        return nil
    }

    // MARK: - Derived state

    var currentTrack: Track? { queue.currentTrack }
    var upNext: [Track] { queue.upNext }
    var upNextQueueIndices: [Int] { queue.upNextQueueIndices }
    var isShuffled: Bool { queue.isShuffled }
    var repeatMode: RepeatMode { queue.repeatMode }
    var contextTitle: String { queue.contextTitle }
    var canGoNext: Bool { queue.canGoNext }

    // MARK: - Starting playback

    /// Replaces the queue and starts the chosen track.
    func play(tracks: [Track], startingAt index: Int, title: String) {
        guard !tracks.isEmpty else { return }
        let start = min(max(index, 0), tracks.count - 1)
        queue.setQueue(
            tracks: tracks,
            startingAt: start,
            title: title,
            shuffle: queue.isShuffled
        )
        startCurrentTrack(at: 0)
    }

    func togglePlayPause() {
        guard currentTrack != nil else { return }
        if isPlaying {
            pause()
        } else {
            resume()
        }
    }

    func resume() {
        guard let track = queue.currentTrack else { return }
        errorMessage = nil
        isPlaying = true

        if hasLoadedCurrentItem {
            isLoading = true
            updateNowPlaying()
            audio.play()
        } else {
            startCurrentTrack(at: position)
        }
    }

    func pause() {
        guard isPlaying else { return }
        isPlaying = false
        isLoading = false
        audio.pause()
        updateNowPlaying()
        persistNow()
    }

    func retry() {
        guard queue.currentTrack != nil else { return }
        errorMessage = nil
        isPlaying = true
        hasLoadedCurrentItem = false
        startCurrentTrack(at: position)
    }

    func clearError() {
        errorMessage = nil
    }

    // MARK: - Transport

    func next() {
        guard !queue.isEmpty else { return }
        switch queue.advance(fromCompletion: false) {
        case .moved, .wrapped:
            startCurrentTrack(at: 0)
        case .reachedEnd, .repeatedCurrent, .none:
            break
        }
    }

    func previous() {
        guard queue.currentTrack != nil else { return }
        if position > 3 || !queue.hasPrevious {
            seek(to: 0)
            return
        }
        if queue.stepBack() {
            startCurrentTrack(at: 0)
        }
    }

    func seek(to seconds: TimeInterval) {
        guard queue.currentTrack != nil else { return }
        let upper = duration > 0 ? duration : max(0, seconds)
        let clamped = min(max(seconds, 0), upper)
        position = clamped
        seekRevision += 1
        audio.seek(to: clamped)
        updateNowPlaying()
        persistNow()
    }

    // MARK: - Queue controls

    func toggleShuffle() {
        queue.toggleShuffle()
        persistNow()
    }

    func cycleRepeat() {
        queue.cycleRepeat()
        persistNow()
    }

    /// Inserts right after the current track. Starts playback if idle.
    func playNext(_ track: Track) {
        if queue.isEmpty {
            play(tracks: [track], startingAt: 0, title: "Queue")
        } else {
            queue.insertNext(track)
            persistNow()
        }
    }

    /// Adds to the end of playback order. Starts playback if idle.
    func addToQueue(_ track: Track) {
        if queue.isEmpty {
            play(tracks: [track], startingAt: 0, title: "Queue")
        } else {
            queue.append(track)
            persistNow()
        }
    }

    func removeFromQueue(atQueueIndex queueIndex: Int) {
        if queue.removeUpNext(queueIndex: queueIndex) {
            persistNow()
        }
    }

    func jumpToQueueItem(_ queueIndex: Int) {
        if queue.jump(toQueueIndex: queueIndex) {
            startCurrentTrack(at: 0)
        }
    }

    func clearUpNext() {
        if queue.removeAllUpNext() > 0 {
            persistNow()
        }
    }

    // MARK: - Persistence

    func persistNow() {
        guard let stateURL else { return }
        let snapshot = PlayerSnapshot(queue: queue, position: position)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? FileManager.default.createDirectory(
            at: stateURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: stateURL, options: [.atomic])
    }

    private func restoreState() {
        guard let stateURL, let data = try? Data(contentsOf: stateURL) else { return }
        guard let snapshot = try? JSONDecoder().decode(PlayerSnapshot.self, from: data) else { return }
        apply(snapshot)
    }

    private func apply(_ snapshot: PlayerSnapshot) {
        queue = snapshot.queue
        guard let track = queue.currentTrack else {
            position = 0
            duration = 0
            return
        }
        duration = max(track.duration, 0)
        var restoredPosition = max(snapshot.position, 0)
        if duration > 0 {
            restoredPosition = min(restoredPosition, duration)
            if restoredPosition >= duration - 1 {
                restoredPosition = 0
            }
        }
        position = restoredPosition
    }

    // MARK: - Track loading

    /// Restored sessions show the track paused without opening the network.
    private func prepareRestoredTrack(_ track: Track, loadNetworkArtwork: Bool = true) {
        isPlaying = false
        isLoading = false
        errorMessage = nil
        duration = max(track.duration, 0)
        hasLoadedCurrentItem = false
        if loadNetworkArtwork {
            loadArtwork(for: track)
        }
        updateNowPlaying()
    }

    private func startCurrentTrack(at start: TimeInterval) {
        guard let track = queue.currentTrack else {
            stopPlayback()
            return
        }

        errorMessage = nil
        isPlaying = true
        isLoading = true
        position = max(start, 0)
        duration = max(track.duration, 0)
        hasLoadedCurrentItem = true
        lastPersistedSecond = -1

        library.recordRecent(track)
        loadArtwork(for: track)
        updateNowPlaying()
        audio.load(
            url: track.streamURL,
            startAt: position,
            autoplay: true,
            durationHint: track.duration
        )
        persistNow()
    }

    private func stopPlayback() {
        audio.stop()
        isPlaying = false
        isLoading = false
        position = 0
        duration = 0
        hasLoadedCurrentItem = false
        errorMessage = nil
        artworkTask?.cancel()
        artwork = nil
        palette = Theme.ambientPalette
        nowPlayingCoordinator?.clear()
    }

    // MARK: - Audio callbacks

    private func bindAudio() {
        let service = audio
        guard !hasBoundAudio else { return }
        bindAudio(to: service)
        hasBoundAudio = true
    }

    private func bindAudio(to service: AudioPlaybackService) {
        service.onTimeUpdate = { [weak self] time in
            self?.handleTimeUpdate(time)
        }
        service.onDurationChange = { [weak self] newDuration in
            self?.handleDurationChange(newDuration)
        }
        service.onPlaying = { [weak self] in
            self?.handleAudioPlaying()
        }
        service.onWaiting = { [weak self] in
            self?.handleAudioWaiting()
        }
        service.onSystemPaused = { [weak self] in
            self?.handleSystemPause()
        }
        service.onEnded = { [weak self] in
            self?.handleTrackEnded()
        }
        service.onFailure = { [weak self] message in
            self?.handleAudioFailure(message)
        }
    }

    private func bindRemoteCommands() {
        nowPlaying.bind(
            NowPlayingCoordinator.Handlers(
                onPlay: { [weak self] in self?.resume() },
                onPause: { [weak self] in self?.pause() },
                onToggle: { [weak self] in self?.togglePlayPause() },
                onNext: { [weak self] in self?.next() },
                onPrevious: { [weak self] in self?.previous() },
                onSeek: { [weak self] time in self?.seek(to: time) }
            )
        )
    }

    private func handleTimeUpdate(_ time: TimeInterval) {
        guard hasLoadedCurrentItem else { return }
        let clamped = duration > 0 ? min(max(time, 0), duration) : max(time, 0)
        position = clamped

        let second = Int(clamped)
        if second != lastPersistedSecond, second % 5 == 0 {
            lastPersistedSecond = second
            persistNow()
        }
    }

    private func handleDurationChange(_ newDuration: TimeInterval) {
        guard newDuration.isFinite, newDuration > 0 else { return }
        duration = newDuration
        if position > newDuration { position = newDuration }
        updateNowPlaying()
    }

    private func handleAudioPlaying() {
        // Also covers auto-resume after an interruption ends.
        if !isPlaying { isPlaying = true }
        if isLoading { isLoading = false }
        if errorMessage != nil { errorMessage = nil }
        updateNowPlaying()
    }

    private func handleAudioWaiting() {
        if isPlaying { isLoading = true }
    }

    private func handleSystemPause() {
        isPlaying = false
        isLoading = false
        updateNowPlaying()
        persistNow()
    }

    private func handleTrackEnded() {
        isLoading = false
        let outcome = queue.advance(fromCompletion: true)

        switch outcome {
        case .repeatedCurrent:
            position = 0
            isPlaying = true
            audio.replayFromBeginning()
            updateNowPlaying()
            persistNow()
        case .moved, .wrapped:
            startCurrentTrack(at: 0)
        case .reachedEnd:
            isPlaying = false
            position = 0
            audio.pause()
            audio.seek(to: 0)
            updateNowPlaying()
            persistNow()
        case .none:
            isPlaying = false
            updateNowPlaying()
        }
    }

    private func handleAudioFailure(_ message: String) {
        isPlaying = false
        isLoading = false
        errorMessage = message
        hasLoadedCurrentItem = false
        updateNowPlaying()
        persistNow()
    }

    // MARK: - Artwork and Now Playing

    private func loadArtwork(for track: Track) {
        artworkTask?.cancel()
        artwork = nil
        palette = Theme.ambientPalette

        guard !track.artworkURLs.isEmpty else { return }
        let trackID = track.id
        let urls = track.artworkURLs

        artworkTask = Task { [weak self] in
            let image = await ArtworkCache.shared.image(for: urls)
            guard !Task.isCancelled, let self, let image, self.queue.currentTrack?.id == trackID else {
                return
            }
            self.artwork = image
            self.palette = ArtworkPalette.extract(from: image)
            self.updateNowPlaying()
        }
    }

    private func updateNowPlaying() {
        guard let nowPlayingCoordinator = nowPlayingCoordinator else { return }
        guard let track = queue.currentTrack else {
            nowPlayingCoordinator.clear()
            return
        }
        nowPlayingCoordinator.update(
            track: track,
            elapsed: position,
            duration: max(duration, track.duration),
            isPlaying: isPlaying,
            artwork: artwork
        )
    }

    // MARK: - Previews

    /// Seeds the queue without touching AVFoundation. Used by preview data.
    func configureForPreview(tracks: [Track], startingAt index: Int = 0, title: String = "Preview") {
        queue.setQueue(tracks: tracks, startingAt: index, title: title, shuffle: false)
        position = 0
        duration = queue.currentTrack?.duration ?? 0
        isPlaying = false
        isLoading = false
        errorMessage = nil
        hasLoadedCurrentItem = false
        if let track = queue.currentTrack {
            loadArtwork(for: track)
            updateNowPlaying()
        }
    }
}
