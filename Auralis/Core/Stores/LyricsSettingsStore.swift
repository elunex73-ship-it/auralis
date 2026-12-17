import AVFoundation
import Combine
import Foundation

/// Persisted lyric preferences: style, source order and timing delays.
/// Stored as a small JSON file in Application Support (not UserDefaults).
@MainActor
final class LyricsSettingsStore: ObservableObject {
    static let delayLimit: TimeInterval = 5

    @Published private(set) var providerOrder: [LyricsProviderID]
    @Published private(set) var disabledProviders: Set<LyricsProviderID>
    @Published var style: LyricsStyle {
        didSet { saveIfNeeded() }
    }
    @Published private(set) var songDelays: [String: TimeInterval]
    @Published private(set) var outputDelays: [String: TimeInterval]
    @Published private(set) var currentOutputProfile: LyricsOutputProfile = .speaker

    private struct Snapshot: Codable, Sendable {
        var providerOrder: [LyricsProviderID] = LyricsProviderID.defaultOrder
        var disabledProviders: [LyricsProviderID] = []
        var style: LyricsStyle = .full
        var songDelays: [String: TimeInterval] = [:]
        var outputDelays: [String: TimeInterval] = [:]
    }

    private enum LoadResult: Sendable {
        case missing
        case failed
        case decoded(Snapshot)
    }

    private let fileURL: URL?
    private let shouldObserveRoute: Bool
    private var hasObservedRoute = false
    private var isLoading = false

    init(
        fileURL: URL? = Persistence.lyricsSettingsURL(),
        observeRoute: Bool = true,
        loadImmediately: Bool = true
    ) {
        self.fileURL = fileURL
        self.shouldObserveRoute = observeRoute
        self.providerOrder = LyricsProviderID.defaultOrder
        self.disabledProviders = []
        self.style = .full
        self.songDelays = [:]
        self.outputDelays = [:]

        if loadImmediately {
            load()
            if observeRoute {
                observeAudioRoute()
                refreshCurrentOutput()
            }
        }
    }

    /// Reads saved lyric settings off the main actor, then starts audio route
    /// observation and refreshes the current output profile.
    func loadFromDisk() async -> String? {
        guard let fileURL = fileURL else {
            activateRouteObservation()
            return nil
        }
        let result = await Task.detached(priority: .userInitiated) { () -> LoadResult in
            guard let data = try? Data(contentsOf: fileURL) else { return .missing }
            do {
                return .decoded(try JSONDecoder().decode(Snapshot.self, from: data))
            } catch {
                return .failed
            }
        }.value

        switch result {
        case .missing:
            activateRouteObservation()
            return nil
        case .failed:
            activateRouteObservation()
            return "Couldn't load lyric settings. Using defaults…"
        case .decoded(let snapshot):
            apply(snapshot)
            activateRouteObservation()
            return nil
        }
    }

    // MARK: - Providers

    var enabledProviderIDs: [LyricsProviderID] {
        providerOrder.filter { !disabledProviders.contains($0) }
    }

    func isEnabled(_ id: LyricsProviderID) -> Bool {
        !disabledProviders.contains(id)
    }

    /// At least one provider always stays enabled.
    func setEnabled(_ enabled: Bool, for id: LyricsProviderID) {
        if enabled {
            guard disabledProviders.contains(id) else { return }
            var updated = disabledProviders
            updated.remove(id)
            disabledProviders = updated
        } else {
            guard enabledProviderIDs.count > 1, !disabledProviders.contains(id) else { return }
            var updated = disabledProviders
            updated.insert(id)
            disabledProviders = updated
        }
        save()
    }

    func moveProvider(_ id: LyricsProviderID, by offset: Int) {
        guard let index = providerOrder.firstIndex(of: id) else { return }
        let target = index + offset
        guard providerOrder.indices.contains(target) else { return }
        var updated = providerOrder
        updated.swapAt(index, target)
        providerOrder = updated
        save()
    }

    func canMoveProvider(_ id: LyricsProviderID, by offset: Int) -> Bool {
        guard let index = providerOrder.firstIndex(of: id) else { return false }
        return providerOrder.indices.contains(index + offset)
    }

    // MARK: - Delays

    func songDelay(for trackID: String) -> TimeInterval {
        songDelays[trackID] ?? 0
    }

    func setSongDelay(_ value: TimeInterval, for trackID: String) {
        let clamped = Self.clamp(value)
        var updated = songDelays
        if abs(clamped) < 0.005 {
            updated.removeValue(forKey: trackID)
        } else {
            updated[trackID] = clamped
        }
        songDelays = updated
        save()
    }

    func resetSongDelay(for trackID: String) {
        guard songDelays[trackID] != nil else { return }
        var updated = songDelays
        updated.removeValue(forKey: trackID)
        songDelays = updated
        save()
    }

    func outputDelay(for profile: LyricsOutputProfile) -> TimeInterval {
        outputDelays[profile.rawValue] ?? 0
    }

    func setOutputDelay(_ value: TimeInterval, for profile: LyricsOutputProfile) {
        let clamped = Self.clamp(value)
        var updated = outputDelays
        if abs(clamped) < 0.005 {
            updated.removeValue(forKey: profile.rawValue)
        } else {
            updated[profile.rawValue] = clamped
        }
        outputDelays = updated
        save()
    }

    /// Sum of the per-song offset and the current output's offset.
    func effectiveDelay(for trackID: String) -> TimeInterval {
        songDelay(for: trackID) + outputDelay(for: currentOutputProfile)
    }

    static func clamp(_ value: TimeInterval) -> TimeInterval {
        guard value.isFinite else { return 0 }
        return min(max(value, -delayLimit), delayLimit)
    }

    // MARK: - Audio route

    func refreshCurrentOutput() {
        let outputs = AVAudioSession.sharedInstance().currentRoute.outputs
        let port = outputs.first(where: { $0.portType != .builtInReceiver }) ?? outputs.first
        let profile = port.map { Self.profile(for: $0.portType) } ?? .speaker
        if profile != currentOutputProfile {
            currentOutputProfile = profile
        }
    }

    static func profile(for portType: AVAudioSession.Port) -> LyricsOutputProfile {
        switch portType {
        case .airPlay:
            return .airPlay
        case .bluetoothA2DP, .bluetoothLE, .bluetoothHFP:
            return .bluetooth
        case .headphones, .headsetMic, .usbAudio, .lineOut:
            return .wired
        case .builtInSpeaker, .builtInReceiver:
            return .speaker
        default:
            return .other
        }
    }

    private func activateRouteObservation() {
        if shouldObserveRoute {
            observeAudioRoute()
        }
        refreshCurrentOutput()
    }

    private func observeAudioRoute() {
        guard !hasObservedRoute else { return }
        hasObservedRoute = true
        let session = AVAudioSession.sharedInstance()
        NotificationCenter.default.addObserver(
            forName: AVAudioSession.routeChangeNotification,
            object: session,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor [weak self] in
                self?.refreshCurrentOutput()
            }
        }
    }

    // MARK: - Persistence

    private func load() {
        guard let fileURL, let data = try? Data(contentsOf: fileURL) else { return }
        guard let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data) else { return }
        apply(snapshot)
    }

    private func apply(_ snapshot: Snapshot) {
        isLoading = true
        defer { isLoading = false }

        var order: [LyricsProviderID] = []
        for id in snapshot.providerOrder where LyricsProviderID.allCases.contains(id) && !order.contains(id) {
            order.append(id)
        }
        for id in LyricsProviderID.defaultOrder where !order.contains(id) {
            order.append(id)
        }
        providerOrder = order
        disabledProviders = Set(snapshot.disabledProviders.filter { LyricsProviderID.allCases.contains($0) })
        if disabledProviders.count >= LyricsProviderID.allCases.count {
            disabledProviders = []
        }
        style = snapshot.style
        songDelays = Self.sanitize(snapshot.songDelays)
        outputDelays = Self.sanitize(snapshot.outputDelays)
    }

    private func saveIfNeeded() {
        guard !isLoading else { return }
        save()
    }

    private func save() {
        guard let fileURL else { return }
        let snapshot = Snapshot(
            providerOrder: providerOrder,
            disabledProviders: Array(disabledProviders),
            style: style,
            songDelays: songDelays,
            outputDelays: outputDelays
        )
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: fileURL, options: [.atomic])
    }

    private static func sanitize(_ values: [String: TimeInterval]) -> [String: TimeInterval] {
        var result: [String: TimeInterval] = [:]
        for (key, value) in values {
            let clamped = clamp(value)
            if abs(clamped) >= 0.005 {
                result[key] = clamped
            }
        }
        return result
    }
}
