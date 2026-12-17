import AVFoundation
import Combine
import Foundation

/// "Tap to the beat" output calibration. Plays a generated 1-second click loop
/// through the current audio route and measures where each tap lands inside
/// the loop. The average offset (in -0.5..<0.5 seconds) is a suggested delay
/// for the current output profile. It includes the listener's reaction time,
/// so the slider stays available for fine tuning.
@MainActor
final class BeatCalibrationEngine: NSObject, ObservableObject {
    @Published private(set) var isRunning = false
    @Published private(set) var tapCount = 0
    @Published private(set) var measuredDelta: TimeInterval?
    @Published private(set) var errorMessage: String?

    private var player: AVAudioPlayer?
    private var samples: [TimeInterval] = []

    func start() {
        guard !isRunning else { return }
        errorMessage = nil
        samples = []
        tapCount = 0
        measuredDelta = nil

        let wav = Self.makeClickLoopWAV()
        do {
            let audioPlayer = try AVAudioPlayer(data: wav)
            audioPlayer.numberOfLoops = -1
            audioPlayer.volume = 0.8
            audioPlayer.prepareToPlay()
            guard audioPlayer.play() else {
                errorMessage = "The click track could not start. Check the audio output and try again."
                return
            }
            player = audioPlayer
            isRunning = true
        } catch {
            errorMessage = "The click track could not start. Check the audio output and try again."
            player = nil
            isRunning = false
        }
    }

    func stop() {
        player?.stop()
        player = nil
        isRunning = false
    }

    func reset() {
        samples = []
        tapCount = 0
        measuredDelta = nil
    }

    /// Records one tap against the current position in the click loop.
    func registerTap() {
        guard isRunning, let player, player.isPlaying else { return }
        let delta = Self.normalizedDelta(forPhase: player.currentTime)
        samples.append(delta)
        tapCount = samples.count
        measuredDelta = Self.trimmedMean(samples)
    }

    // MARK: - Pure helpers (testable)

    /// Maps a phase inside the 1-second loop to -0.5..<0.5 seconds.
    nonisolated static func normalizedDelta(forPhase phase: TimeInterval) -> TimeInterval {
        guard phase.isFinite else { return 0 }
        let wrapped = phase - floor(phase)
        return wrapped > 0.5 ? wrapped - 1 : wrapped
    }

    /// Averages the middle samples after trimming outliers from both ends.
    nonisolated static func trimmedMean(_ samples: [TimeInterval]) -> TimeInterval? {
        guard !samples.isEmpty else { return nil }
        let sorted = samples.sorted()
        let count = sorted.count
        let trim: Int
        if count >= 5 {
            trim = max(1, count / 5)
        } else if count >= 3 {
            trim = 1
        } else {
            trim = 0
        }
        let kept = sorted[trim..<(count - trim)]
        guard !kept.isEmpty else { return nil }
        return kept.reduce(0, +) / Double(kept.count)
    }

    /// Generates a mono 16-bit PCM WAV: a short decaying sine click at the
    /// start of each 1-second loop, followed by silence.
    nonisolated static func makeClickLoopWAV(
        sampleRate: Int = 44100,
        duration: TimeInterval = 1.0,
        clickDuration: TimeInterval = 0.02,
        frequency: Double = 1000
    ) -> Data {
        let rate = max(8000, sampleRate)
        let totalSamples = max(1, Int((Double(rate) * max(0.1, duration)).rounded()))
        let clickSamples = min(totalSamples, max(1, Int(Double(rate) * clickDuration)))
        let dataSize = totalSamples * 2

        var data = Data(capacity: 44 + dataSize)
        data.append(contentsOf: Array("RIFF".utf8))
        appendUInt32(&data, UInt32(36 + dataSize))
        data.append(contentsOf: Array("WAVE".utf8))
        data.append(contentsOf: Array("fmt ".utf8))
        appendUInt32(&data, 16)
        appendUInt16(&data, 1) // PCM
        appendUInt16(&data, 1) // mono
        appendUInt32(&data, UInt32(rate))
        appendUInt32(&data, UInt32(rate * 2)) // byte rate
        appendUInt16(&data, 2) // block align
        appendUInt16(&data, 16) // bits per sample
        data.append(contentsOf: Array("data".utf8))
        appendUInt32(&data, UInt32(dataSize))

        let decay = max(0.002, clickDuration * 0.25)
        for index in 0..<totalSamples {
            var value = 0.0
            if index < clickSamples {
                let t = Double(index) / Double(rate)
                let envelope = exp(-t / decay)
                value = sin(2 * Double.pi * frequency * t) * envelope * 0.6
            }
            let clamped = max(-1.0, min(1.0, value))
            appendInt16(&data, Int16(clamped * Double(Int16.max)))
        }
        return data
    }

    private nonisolated static func appendUInt32(_ data: inout Data, _ value: UInt32) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { buffer in
            data.append(contentsOf: buffer)
        }
    }

    private nonisolated static func appendUInt16(_ data: inout Data, _ value: UInt16) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { buffer in
            data.append(contentsOf: buffer)
        }
    }

    private nonisolated static func appendInt16(_ data: inout Data, _ value: Int16) {
        var little = value.littleEndian
        withUnsafeBytes(of: &little) { buffer in
            data.append(contentsOf: buffer)
        }
    }
}
