import Foundation

struct LyricsMergeCandidate: Sendable {
    let providerID: LyricsProviderID
    let lyrics: Lyrics
}

enum LyricsMergeOutcome: Sendable {
    case lyrics(Lyrics)
    case failure(LyricsProviderError)
}

/// Merges lyric results by real timing quality, then by provider order.
/// Word-synced beats line-synced, line-synced beats instrumental, and
/// instrumental beats unsynced text. Unsynced text is only returned when no
/// provider had an error, so a temporary outage is not hidden behind plain
/// text when a timed lyric might still exist.
enum LyricsMerger {
    static func rank(_ lyrics: Lyrics) -> Int {
        if lyrics.isInstrumental { return 2 }
        switch lyrics.syncQuality {
        case .word:
            return 4
        case .line:
            return 3
        case .unsynced:
            return lyrics.lines.isEmpty ? 0 : 1
        }
    }

    static func merge(
        _ candidates: [LyricsMergeCandidate],
        failures: [LyricsProviderError]
    ) -> LyricsMergeOutcome {
        var bestIndex: Int?
        var bestRank = 0

        for (index, candidate) in candidates.enumerated() {
            let candidateRank = rank(candidate.lyrics)
            guard candidateRank > 0 else { continue }
            if candidateRank == 4 {
                return .lyrics(candidate.lyrics)
            }
            if candidateRank > bestRank {
                bestRank = candidateRank
                bestIndex = index
            }
        }

        if let bestIndex {
            let chosen = candidates[bestIndex].lyrics
            if bestRank >= 2 {
                return .lyrics(chosen)
            }
            if bestRank == 1, failures.isEmpty {
                return .lyrics(chosen)
            }
        }

        if let failure = dominantFailure(failures) {
            return .failure(failure)
        }
        return .failure(.notFound)
    }

    static func dominantFailure(_ failures: [LyricsProviderError]) -> LyricsProviderError? {
        let meaningful = failures.filter { !$0.isNotFound }
        guard !meaningful.isEmpty else { return nil }
        if meaningful.contains(where: { $0 == .offline }) {
            return .offline
        }

        var bestRateLimit: (error: LyricsProviderError, wait: TimeInterval)?
        for failure in meaningful {
            if case .rateLimited(let retryAfter) = failure {
                let wait = retryAfter ?? 0
                if bestRateLimit == nil || wait > (bestRateLimit?.wait ?? 0) {
                    bestRateLimit = (failure, wait)
                }
            }
        }
        if let bestRateLimit {
            return bestRateLimit.error
        }
        return meaningful.first
    }
}

/// Fetches lyrics from enabled providers in the user's order, merges them and
/// caches the winning result on disk. Only title, artist, duration and the
/// provider's own query parameters are sent. No user identifiers, analytics
/// or ads are involved.
actor LyricsService {
    static let shared = LyricsService()

    private let providers: [LyricsProviderID: any LyricsProvider]
    private let cache: LyricsCache

    init(providers: [any LyricsProvider]? = nil, cache: LyricsCache = LyricsCache.shared) {
        let list: [any LyricsProvider] = providers ?? [
            LRCLIBLyricsProvider(),
            AMLLLyricsProvider(),
            LRCMuxLyricsProvider(),
            BiniLyricsProvider(),
            NetEaseLyricsProvider(),
            KuGouLyricsProvider(),
            QQMusicLyricsProvider()
        ]
        var registry: [LyricsProviderID: any LyricsProvider] = [:]
        for provider in list {
            registry[provider.id] = provider
        }
        self.providers = registry
        self.cache = cache
    }

    /// Returns a saved lyric if one exists for artist + title + duration.
    func cachedLyrics(for track: Track) async -> Lyrics? {
        await cache.load(for: track)
    }

    /// Checks the cache first unless `forceRefresh` is true. Providers are
    /// asked in the given order, skipping any provider that is not registered.
    /// The loop stops as soon as a word-synced result is found.
    func fetchLyrics(
        for track: Track,
        providerIDs: [LyricsProviderID],
        forceRefresh: Bool = false
    ) async throws -> Lyrics {
        if !forceRefresh, let cached = await cache.load(for: track) {
            return cached
        }
        try Task.checkCancellation()

        var ordered: [LyricsProviderID] = []
        for id in providerIDs where providers[id] != nil && !ordered.contains(id) {
            ordered.append(id)
        }
        if ordered.isEmpty {
            for id in LyricsProviderID.defaultOrder where providers[id] != nil && !ordered.contains(id) {
                ordered.append(id)
            }
        }

        var candidates: [LyricsMergeCandidate] = []
        var failures: [LyricsProviderError] = []

        for id in ordered {
            try Task.checkCancellation()
            guard let provider = providers[id] else { continue }
            do {
                let lyrics = try await provider.lyrics(for: track)
                guard LyricsMerger.rank(lyrics) > 0 else { continue }

                // Stop early: nothing can beat word-synced timing.
                if lyrics.syncQuality == .word, !lyrics.isInstrumental {
                    await cache.save(lyrics, for: track)
                    return lyrics
                }
                candidates.append(LyricsMergeCandidate(providerID: id, lyrics: lyrics))
            } catch is CancellationError {
                throw CancellationError()
            } catch let error as LyricsProviderError {
                if !error.isNotFound {
                    failures.append(error)
                }
            } catch {
                failures.append(.network)
            }
        }

        switch LyricsMerger.merge(candidates, failures: failures) {
        case .lyrics(let lyrics):
            await cache.save(lyrics, for: track)
            return lyrics
        case .failure(let error):
            throw error
        }
    }
}
