import Combine
import Foundation

/// Drives the lyric loading states for the full-screen lyrics view. It checks
/// the disk cache first, then asks the enabled providers in order. A track
/// change cancels the previous request so late results never replace the
/// current song's lyrics.
@MainActor
final class LyricsController: ObservableObject {
    enum State: Equatable {
        case idle
        case loading
        case loaded(Lyrics, isFromCache: Bool)
        case instrumental(Lyrics, isFromCache: Bool)
        case notFound
        case unavailable(message: String, isOffline: Bool, retryAfter: Date?)
    }

    @Published private(set) var state: State = .idle

    private let service: LyricsService
    private let network: NetworkMonitor
    private var loadTask: Task<Void, Never>?
    private var activeToken = UUID()
    private var currentTrackID: String?

    init(
        service: LyricsService = LyricsService.shared,
        network: NetworkMonitor = NetworkMonitor.shared,
        initialState: State = .idle
    ) {
        self.service = service
        self.network = network
        self.state = initialState
    }

    var loadedLyrics: Lyrics? {
        switch state {
        case .loaded(let lyrics, _), .instrumental(let lyrics, _):
            return lyrics
        default:
            return nil
        }
    }

    func load(track: Track, providerIDs: [LyricsProviderID]) {
        if currentTrackID == track.id {
            switch state {
            case .loaded, .instrumental, .notFound, .loading:
                return
            default:
                break
            }
        }

        loadTask?.cancel()
        currentTrackID = track.id
        let token = UUID()
        activeToken = token
        state = .loading

        loadTask = Task { @MainActor [weak self] in
            guard let self else { return }

            if let cached = await self.service.cachedLyrics(for: track) {
                guard !Task.isCancelled, self.activeToken == token else { return }
                self.apply(cached, isFromCache: true)
                return
            }
            guard !Task.isCancelled, self.activeToken == token else { return }

            if !self.network.isConnected {
                self.state = .unavailable(
                    message: "You are offline. Connect to the internet to find lyrics for this song.",
                    isOffline: true,
                    retryAfter: nil
                )
                return
            }

            await self.fetch(track: track, providerIDs: providerIDs, token: token)
        }
    }

    func retry(track: Track, providerIDs: [LyricsProviderID]) {
        loadTask?.cancel()
        currentTrackID = track.id
        let token = UUID()
        activeToken = token
        state = .loading
        loadTask = Task { @MainActor [weak self] in
            guard let self else { return }
            await self.fetch(track: track, providerIDs: providerIDs, token: token)
        }
    }

    func cancel() {
        loadTask?.cancel()
        loadTask = nil
        activeToken = UUID()
    }

    // MARK: - Private

    private func fetch(track: Track, providerIDs: [LyricsProviderID], token: UUID) async {
        do {
            let lyrics = try await service.fetchLyrics(
                for: track,
                providerIDs: providerIDs,
                forceRefresh: true
            )
            guard !Task.isCancelled, activeToken == token else { return }
            apply(lyrics, isFromCache: false)
        } catch is CancellationError {
            return
        } catch let error as LyricsProviderError {
            guard !Task.isCancelled, activeToken == token else { return }
            state = Self.state(for: error)
        } catch {
            guard !Task.isCancelled, activeToken == token else { return }
            state = .unavailable(
                message: "Lyrics could not be loaded. Try again.",
                isOffline: false,
                retryAfter: nil
            )
        }
    }

    private func apply(_ lyrics: Lyrics, isFromCache: Bool) {
        if lyrics.isInstrumental {
            state = .instrumental(lyrics, isFromCache: isFromCache)
        } else if lyrics.lines.isEmpty {
            state = .notFound
        } else {
            state = .loaded(lyrics, isFromCache: isFromCache)
        }
    }

    private static func state(for error: LyricsProviderError) -> State {
        switch error {
        case .notFound:
            return .notFound
        case .offline:
            return .unavailable(
                message: "You are offline. Connect to the internet to find lyrics for this song.",
                isOffline: true,
                retryAfter: nil
            )
        case .rateLimited(let retryAfter):
            let wait = max(1, retryAfter ?? 30)
            let message: String
            if let retryAfter, retryAfter > 0 {
                message = "The lyric services are busy. Try again in about \(Int(retryAfter.rounded(.up))) seconds."
            } else {
                message = "The lyric services are busy. Wait a moment, then try again."
            }
            return .unavailable(
                message: message,
                isOffline: false,
                retryAfter: Date().addingTimeInterval(wait)
            )
        case .http(let status):
            return .unavailable(
                message: "A lyric service returned an error (HTTP \(status)). Try again.",
                isOffline: false,
                retryAfter: nil
            )
        case .invalidResponse, .decoding:
            return .unavailable(
                message: "A lyric service sent an unexpected response. Try again.",
                isOffline: false,
                retryAfter: nil
            )
        case .network:
            return .unavailable(
                message: "Could not reach the lyric services. Check your connection and try again.",
                isOffline: false,
                retryAfter: nil
            )
        case .unavailable(let detail):
            return .unavailable(
                message: "Lyrics are unavailable right now. \(detail)",
                isOffline: false,
                retryAfter: nil
            )
        }
    }
}
