import AVFoundation
import Combine
import Foundation

/// Owns the single AVPlayer used by the app. It reports events through
/// closures so `PlayerStore` stays the one source of truth for UI state.
@MainActor
final class AudioPlaybackService {
    var onTimeUpdate: ((TimeInterval) -> Void)?
    var onDurationChange: ((TimeInterval) -> Void)?
    var onPlaying: (() -> Void)?
    var onWaiting: (() -> Void)?
    var onSystemPaused: (() -> Void)?
    var onEnded: (() -> Void)?
    var onFailure: ((String) -> Void)?

    private let player = AVPlayer()
    private var timeObserver: Any?
    private var playerCancellables = Set<AnyCancellable>()
    private var itemCancellables = Set<AnyCancellable>()
    private var sessionObservers: [NSObjectProtocol] = []

    private var wantsToPlay = false
    private var pendingStart: TimeInterval = 0
    private var isSeekingForStart = false
    private var pausedByInterruption = false
    private var durationHint: TimeInterval = 0

    private(set) var hasLoadedItem = false
    private(set) var isSessionConfigured = false

    init() {
        configureAudioSession()
        player.automaticallyWaitsToMinimizeStalling = true
        player.allowsExternalPlayback = true
        observePlayer()
        observeAudioSession()
        addTimeObserver()
    }

    // MARK: - Transport

    /// Replaces the current item. When `startAt` is greater than zero the
    /// player seeks before it starts, which is how restored sessions and
    /// manual seeks during loading are honored.
    func load(url: URL, startAt: TimeInterval, autoplay: Bool, durationHint: TimeInterval) {
        guard activateSession() else { return }

        wantsToPlay = autoplay
        pendingStart = max(0, startAt)
        isSeekingForStart = false
        self.durationHint = max(0, durationHint)
        hasLoadedItem = true
        pausedByInterruption = false

        itemCancellables.removeAll()
        let item = AVPlayerItem(url: url)
        observe(item)
        player.replaceCurrentItem(with: item)
    }

    /// Starts or resumes playback of the loaded item.
    func play() {
        guard hasLoadedItem else { return }
        wantsToPlay = true
        guard activateSession() else { return }

        if player.currentItem?.status == .readyToPlay {
            if pendingStart > 0.05 {
                startPendingIfNeeded()
            } else {
                player.play()
            }
        } else {
            onWaiting?()
        }
    }

    func pause() {
        wantsToPlay = false
        player.pause()
    }

    /// Seeks immediately when the item is ready. Before then the target is
    /// stored and applied as soon as the item becomes ready.
    func seek(to seconds: TimeInterval) {
        let target = max(0, seconds)
        guard let item = player.currentItem, item.status == .readyToPlay, !isSeekingForStart else {
            pendingStart = target
            return
        }
        pendingStart = 0
        let time = CMTime(seconds: target, preferredTimescale: 600)
        player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero)
    }

    /// Seeks to zero and plays, used for repeat-one after a track ends.
    func replayFromBeginning() {
        guard hasLoadedItem, activateSession() else { return }
        wantsToPlay = true
        pendingStart = 0
        isSeekingForStart = false

        guard let item = player.currentItem, item.status == .readyToPlay else {
            onWaiting?()
            return
        }
        player.seek(to: .zero, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
            Task { @MainActor [weak self] in
                guard let self else { return }
                if self.wantsToPlay {
                    self.player.play()
                }
            }
        }
    }

    func stop() {
        wantsToPlay = false
        pausedByInterruption = false
        isSeekingForStart = false
        pendingStart = 0
        hasLoadedItem = false
        player.pause()
        player.replaceCurrentItem(with: nil)
        itemCancellables.removeAll()
    }

    // MARK: - Setup

    private func configureAudioSession() {
        do {
            try AVAudioSession.sharedInstance().setCategory(
                .playback,
                mode: .default,
                options: [.allowAirPlay]
            )
            isSessionConfigured = true
        } catch {
            isSessionConfigured = false
            print("Auralis: audio session category could not be set: \(error)")
        }
    }

    private func activateSession() -> Bool {
        do {
            try AVAudioSession.sharedInstance().setActive(true)
            return true
        } catch {
            hasLoadedItem = false
            wantsToPlay = false
            onFailure?("Audio could not start. Check that no other app is blocking playback, then try again.")
            return false
        }
    }

    private func observePlayer() {
        player.publisher(for: \.timeControlStatus, options: [.initial, .new])
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                Task { @MainActor [weak self] in
                    self?.timeControlChanged(status)
                }
            }
            .store(in: &playerCancellables)
    }

    private func observe(_ item: AVPlayerItem) {
        item.publisher(for: \.status)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in
                Task { @MainActor [weak self] in
                    self?.itemStatusChanged(status)
                }
            }
            .store(in: &itemCancellables)

        NotificationCenter.default
            .publisher(for: .AVPlayerItemDidPlayToEndTime, object: item)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                Task { @MainActor [weak self] in
                    self?.handleEnded()
                }
            }
            .store(in: &itemCancellables)
    }

    private func addTimeObserver() {
        let interval = CMTime(seconds: 0.25, preferredTimescale: 600)
        timeObserver = player.addPeriodicTimeObserver(forInterval: interval, queue: .main) { [weak self] time in
            let seconds = time.seconds
            guard seconds.isFinite else { return }
            Task { @MainActor [weak self] in
                self?.onTimeUpdate?(max(0, seconds))
            }
        }
    }

    private func observeAudioSession() {
        let session = AVAudioSession.sharedInstance()
        let center = NotificationCenter.default

        let interruption = center.addObserver(
            forName: AVAudioSession.interruptionNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            let typeRaw = (notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? NSNumber)?.uintValue
            let optionsRaw = (notification.userInfo?[AVAudioSessionInterruptionOptionKey] as? NSNumber)?.uintValue
            Task { @MainActor [weak self] in
                self?.handleInterruption(typeRaw: typeRaw, optionsRaw: optionsRaw)
            }
        }
        sessionObservers.append(interruption)

        let routeChange = center.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: session,
            queue: .main
        ) { [weak self] notification in
            let reasonRaw = (notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? NSNumber)?.uintValue
            Task { @MainActor [weak self] in
                self?.handleRouteChange(reasonRaw: reasonRaw)
            }
        }
        sessionObservers.append(routeChange)

        let reset = center.addObserver(
            forName: AVAudioSession.mediaServicesWereResetNotification,
            object: session,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.handleMediaServicesReset()
            }
        }
        sessionObservers.append(reset)
    }

    // MARK: - Player events

    private func timeControlChanged(_ status: AVPlayer.TimeControlStatus) {
        switch status {
        case .playing:
            onPlaying?()
        case .waitingToPlayAtSpecifiedRate:
            onWaiting?()
        case .paused:
            break
        @unknown default:
            break
        }
    }

    private func itemStatusChanged(_ status: AVPlayerItem.Status) {
        switch status {
        case .readyToPlay:
            if let duration = player.currentItem?.duration.seconds, duration.isFinite, duration > 0 {
                onDurationChange?(duration)
            } else if durationHint > 0 {
                onDurationChange?(durationHint)
            }
            startPendingIfNeeded()
        case .failed:
            let message = Self.message(for: player.currentItem?.error)
            hasLoadedItem = false
            wantsToPlay = false
            isSeekingForStart = false
            onFailure?(message)
        case .unknown:
            break
        @unknown default:
            break
        }
    }

    private func startPendingIfNeeded() {
        guard hasLoadedItem,
              !isSeekingForStart,
              let item = player.currentItem,
              item.status == .readyToPlay
        else { return }

        let start = pendingStart
        if start > 0.05 {
            isSeekingForStart = true
            let time = CMTime(seconds: start, preferredTimescale: 600)
            player.seek(to: time, toleranceBefore: .zero, toleranceAfter: .zero) { [weak self] _ in
                Task { @MainActor [weak self] in
                    guard let self else { return }
                    self.isSeekingForStart = false
                    self.pendingStart = 0
                    if self.wantsToPlay {
                        self.player.play()
                    }
                }
            }
        } else {
            pendingStart = 0
            if wantsToPlay {
                player.play()
            }
        }
    }

    private func handleEnded() {
        guard hasLoadedItem else { return }
        wantsToPlay = false
        onEnded?()
    }

    // MARK: - Audio session events

    private func handleInterruption(typeRaw: UInt?, optionsRaw: UInt?) {
        guard let typeRaw, let type = AVAudioSession.InterruptionType(rawValue: typeRaw) else { return }

        switch type {
        case .began:
            let wasActive = wantsToPlay
                || player.timeControlStatus == .playing
                || player.timeControlStatus == .waitingToPlayAtSpecifiedRate
            if wasActive {
                pausedByInterruption = true
                wantsToPlay = false
                player.pause()
                onSystemPaused?()
            }
        case .ended:
            guard pausedByInterruption else { return }
            pausedByInterruption = false
            let shouldResume = optionsRaw
                .map { AVAudioSession.InterruptionOptions(rawValue: $0).contains(.shouldResume) }
                ?? false
            guard shouldResume, hasLoadedItem else { return }
            if activateSession() {
                wantsToPlay = true
                player.play()
            }
        @unknown default:
            break
        }
    }

    private func handleRouteChange(reasonRaw: UInt?) {
        guard let reasonRaw, let reason = AVAudioSession.RouteChangeReason(rawValue: reasonRaw) else { return }
        guard reason == .oldDeviceUnavailable else { return }

        // Headphones were unplugged. Pause instead of surprising everyone
        // through the phone speaker.
        if wantsToPlay || player.timeControlStatus == .playing {
            wantsToPlay = false
            player.pause()
            onSystemPaused?()
        }
    }

    private func handleMediaServicesReset() {
        wantsToPlay = false
        hasLoadedItem = false
        pausedByInterruption = false
        onSystemPaused?()
        onFailure?("Audio was reset by iOS. Tap play to start the track again.")
    }

    // MARK: - Messages

    private static func message(for error: Error?) -> String {
        guard let error else { return "This track could not be played. Try again." }
        let nsError = error as NSError

        if nsError.domain == NSURLErrorDomain {
            switch nsError.code {
            case NSURLErrorNotConnectedToInternet, NSURLErrorDataNotAllowed,
                 NSURLErrorCannotConnectToHost, NSURLErrorCannotFindHost,
                 NSURLErrorDNSLookupFailed, NSURLErrorInternationalRoamingOff:
                return "You're offline. Connect to the internet to stream this track."
            case NSURLErrorTimedOut:
                return "The stream timed out. Check your connection and try again."
            case NSURLErrorNetworkConnectionLost:
                return "The connection dropped. Tap retry to continue."
            default:
                break
            }
        }

        if nsError.domain == AVFoundationErrorDomain {
            return "This track is not available right now. It may have been removed or hidden by the artist."
        }
        return "This track could not be played. Try again or pick another song."
    }
}
