import Combine
import Foundation
import os
import UIKit

/// One real piece of startup work. `run` returns nil on success or a short,
/// friendly message when the step failed and the app should continue degraded.
struct StartupStep: Identifiable, Sendable {
    let id: String
    let label: String
    let weight: Double
    let timeout: TimeInterval
    let timeoutMessage: String
    let run: @Sendable @MainActor () async -> String?

    init(
        id: String,
        label: String,
        weight: Double,
        timeout: TimeInterval = 10,
        timeoutMessage: String,
        run: @escaping @Sendable @MainActor () async -> String?
    ) {
        self.id = id
        self.label = label
        self.weight = weight
        self.timeout = timeout
        self.timeoutMessage = timeoutMessage
        self.run = run
    }
}

/// Runs the real startup steps behind the splash. Progress is the completed
/// weight divided by the total weight; status text is the label of the step
/// that is running now. Every step has a timeout and the whole run has an
/// overall cap, so the app always reaches the main UI.
@MainActor
final class StartupCoordinator: ObservableObject {
    static let minimumDisplayDuration: TimeInterval = 0.6
    static let minimumStatusHold: TimeInterval = 0.25
    static let slowHintDelay: TimeInterval = 5.0
    static let overallTimeout: TimeInterval = 15.0
    static let announcementInterval: TimeInterval = 1.2

    @Published private(set) var statusText: String
    @Published private(set) var progress: Double = 0
    @Published private(set) var failureMessage: String?
    @Published private(set) var showSlowHint = false
    @Published private(set) var isFinished = false
    @Published private(set) var isDegraded = false

    private let steps: [StartupStep]
    private let totalWeight: Double
    private let testDelay: TimeInterval
    private let createdAt: TimeInterval
    private let logger = Logger(subsystem: "com.example.auralis", category: "Startup")
    private let signposter = OSSignposter(subsystem: "com.example.auralis", category: "Startup")

    private var startupTask: Task<Void, Never>?
    private var slowHintTask: Task<Void, Never>?
    private var signpostState: OSSignpostIntervalState?
    private var hasStarted = false
    private var splashVisibleAt: TimeInterval?
    private var lastStatusChange: TimeInterval?
    private var lastAnnouncement: TimeInterval?
    private var completedWeight: Double = 0

    init(library: LibraryStore, lyricsSettings: LyricsSettingsStore, player: PlayerStore) {
        let delay = Self.testStartupDelay()
        let steps = Self.makeSteps(library: library, lyricsSettings: lyricsSettings, player: player)
        self.testDelay = delay
        self.steps = steps
        self.totalWeight = steps.reduce(0) { $0 + $1.weight }
        self.statusText = steps.first?.label ?? "Starting up…"
        self.createdAt = ProcessInfo.processInfo.systemUptime
    }

    // MARK: - Lifecycle

    /// Starts the startup work. Safe to call more than once.
    func start() {
        guard !hasStarted else { return }
        hasStarted = true
        logger.info("Startup began")
        announceStatusIfNeeded()
        signpostState = signposter.beginInterval("Startup")
        startupTask = Task { [weak self] in
            await self?.runSteps()
        }
    }

    /// Records when the SwiftUI splash first appeared. Used for cold-start
    /// timing logs and Instruments signposts.
    func markSplashVisible() {
        guard splashVisibleAt == nil else { return }
        let now = ProcessInfo.processInfo.systemUptime
        splashVisibleAt = now
        let elapsedMs = Int(((now - createdAt) * 1000).rounded())
        logger.info("Splash visible \(elapsedMs, privacy: .public) ms after coordinator init")
    }

    // MARK: - Steps

    private static func makeSteps(
        library: LibraryStore,
        lyricsSettings: LyricsSettingsStore,
        player: PlayerStore
    ) -> [StartupStep] {
        [
            StartupStep(
                id: "library",
                label: "Loading your library…",
                weight: 3,
                timeoutMessage: "Couldn't load your library in time. Continuing…"
            ) {
                await library.loadFromDisk()
            },
            StartupStep(
                id: "lyrics-settings",
                label: "Loading lyric settings…",
                weight: 1,
                timeoutMessage: "Couldn't load lyric settings in time. Using defaults…"
            ) {
                await lyricsSettings.loadFromDisk()
            },
            StartupStep(
                id: "session",
                label: "Restoring your session…",
                weight: 2,
                timeoutMessage: "Couldn't restore your session in time. Starting fresh…"
            ) {
                await player.restoreSession()
            },
            StartupStep(
                id: "audio-engine",
                label: "Preparing audio engine…",
                weight: 2,
                timeoutMessage: "Audio setup took too long. Continuing…"
            ) {
                await player.prepareAudioEngine()
            },
            StartupStep(
                id: "cached-artwork",
                label: "Loading cached artwork…",
                weight: 1,
                timeoutMessage: "Couldn't load cached artwork in time. Continuing…"
            ) {
                await player.preloadCachedArtwork()
            }
        ]
    }

    private func runSteps() async {
        let start = ProcessInfo.processInfo.systemUptime
        let deadline = start + Self.overallTimeout
        let minDisplayEnd = start + Self.minimumDisplayDuration
        lastStatusChange = start

        slowHintTask = Task { [weak self] in
            let nanoseconds = UInt64(Self.slowHintDelay * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
            guard !Task.isCancelled, let self, !self.isFinished else { return }
            self.showSlowHint = true
        }

        // UI-test hook only. Production launches have no delay.
        if testDelay > 0 {
            let nanoseconds = UInt64(testDelay * 1_000_000_000)
            try? await Task.sleep(nanoseconds: nanoseconds)
        }

        var degraded = false
        for step in steps {
            if Task.isCancelled { break }

            let now = ProcessInfo.processInfo.systemUptime
            if now >= deadline {
                degraded = true
                failureMessage = failureMessage ?? "Startup took too long. Continuing with saved data…"
                break
            }

            let remaining = deadline - now
            let stepTimeout = min(step.timeout, max(0.1, remaining))
            setStatus(step.label)

            let message = await runStep(step, timeout: stepTimeout)
            if let message {
                degraded = true
                failureMessage = message
                logger.error("Startup step \(step.id, privacy: .public) failed: \(message, privacy: .public)")
            }

            completedWeight += step.weight
            progress = totalWeight > 0 ? min(max(completedWeight / totalWeight, 0), 1) : 1
            await holdStatusIfNeeded()
        }

        let now = ProcessInfo.processInfo.systemUptime
        if now < minDisplayEnd {
            if !degraded {
                setStatus("Almost ready…")
            }
            let remaining = minDisplayEnd - now
            try? await Task.sleep(nanoseconds: UInt64(max(remaining, 0) * 1_000_000_000))
        }

        slowHintTask?.cancel()
        slowHintTask = nil
        showSlowHint = false
        isDegraded = degraded
        progress = 1
        isFinished = true

        if let signpostState = signpostState {
            signposter.endInterval("Startup", signpostState)
            self.signpostState = nil
        }
        let elapsedMs = Int(((ProcessInfo.processInfo.systemUptime - start) * 1000).rounded())
        logger.info("Startup finished in \(elapsedMs, privacy: .public) ms; degraded=\(degraded, privacy: .public)")
    }

    private enum StepResult: Sendable {
        case finished(String?)
        case timedOut
    }

    /// Resumes a continuation exactly once from whichever task finishes first.
    /// A task group cannot be used here: it waits for every child before it
    /// returns, so a hung step would defeat the timeout.
    private final class StepGate: @unchecked Sendable {
        private let lock = NSLock()
        private var continuation: CheckedContinuation<StepResult, Never>?

        init(_ continuation: CheckedContinuation<StepResult, Never>) {
            self.continuation = continuation
        }

        func resume(_ result: StepResult) {
            lock.lock()
            let continuation = self.continuation
            self.continuation = nil
            lock.unlock()
            continuation?.resume(returning: result)
        }
    }

    private func runStep(_ step: StartupStep, timeout: TimeInterval) async -> String? {
        let run = step.run
        let result = await withCheckedContinuation { (continuation: CheckedContinuation<StepResult, Never>) in
            let gate = StepGate(continuation)
            let stepTask = Task { @MainActor in
                let message = await run()
                gate.resume(.finished(message))
            }
            Task {
                let nanoseconds = UInt64(max(timeout, 0.05) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: nanoseconds)
                stepTask.cancel()
                gate.resume(.timedOut)
            }
        }

        switch result {
        case .finished(let message):
            return message
        case .timedOut:
            return step.timeoutMessage
        }
    }

    // MARK: - Status and accessibility

    private func setStatus(_ text: String) {
        guard statusText != text else { return }
        statusText = text
        lastStatusChange = ProcessInfo.processInfo.systemUptime
        announceStatusIfNeeded()
    }

    private func holdStatusIfNeeded() async {
        guard let lastStatusChange = lastStatusChange else { return }
        let elapsed = ProcessInfo.processInfo.systemUptime - lastStatusChange
        let remaining = Self.minimumStatusHold - elapsed
        if remaining > 0 {
            try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
        }
    }

    private func announceStatusIfNeeded() {
        guard UIAccessibility.isVoiceOverRunning else { return }
        let now = ProcessInfo.processInfo.systemUptime
        if let lastAnnouncement = lastAnnouncement, now - lastAnnouncement < Self.announcementInterval {
            return
        }
        lastAnnouncement = now
        let percent = Int((min(max(progress, 0), 1) * 100).rounded())
        let spokenStatus = statusText.replacingOccurrences(of: "…", with: "")
        UIAccessibility.post(notification: .announcement, argument: "\(spokenStatus), \(percent) percent")
    }

    private static func testStartupDelay() -> TimeInterval {
        guard let raw = ProcessInfo.processInfo.environment["AURALIS_UI_TEST_STARTUP_DELAY_MS"],
              let milliseconds = Double(raw),
              milliseconds > 0 else { return 0 }
        return min(milliseconds / 1000, 8)
    }
}
