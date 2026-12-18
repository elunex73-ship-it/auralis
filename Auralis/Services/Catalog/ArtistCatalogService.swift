import CryptoKit
import Foundation

/// Names from the listener's own library and history that help rank artists.
struct LibraryArtistSignals: Sendable, Hashable {
    var followedNames: Set<String> = []
    var favoriteArtistNames: Set<String> = []
    var recentArtistNames: Set<String> = []

    var isEmpty: Bool {
        followedNames.isEmpty && favoriteArtistNames.isEmpty && recentArtistNames.isEmpty
    }

    @MainActor
    static func current(in library: LibraryStore) -> LibraryArtistSignals {
        var signals = LibraryArtistSignals()
        for artist in library.followedArtists {
            let key = LyricsMatch.key(artist.displayName)
            if !key.isEmpty { signals.followedNames.insert(key) }
        }
        for track in library.favoriteTracks {
            let key = LyricsMatch.key(LyricsMatch.leadArtist(track.artistName))
            if !key.isEmpty { signals.favoriteArtistNames.insert(key) }
        }
        for track in library.recentlyPlayed {
            let key = LyricsMatch.key(LyricsMatch.leadArtist(track.artistName))
            if !key.isEmpty { signals.recentArtistNames.insert(key) }
        }
        return signals
    }

    /// 0...1 affinity score for an artist name.
    func score(for artistName: String) -> Double {
        let key = LyricsMatch.key(LyricsMatch.leadArtist(artistName))
        guard !key.isEmpty else { return 0 }
        if followedNames.contains(key) { return 1.0 }
        if favoriteArtistNames.contains(key) { return 0.75 }
        if recentArtistNames.contains(key) { return 0.5 }
        if key.count >= 4 {
            if followedNames.contains(where: { $0.contains(key) || key.contains($0) }) { return 0.85 }
            if favoriteArtistNames.contains(where: { $0.contains(key) || key.contains($0) }) { return 0.6 }
            if recentArtistNames.contains(where: { $0.contains(key) || key.contains($0) }) { return 0.4 }
        }
        return 0
    }
}

/// Tunable weights for the artist match score. They add up to 1.0.
/// Change these constants to tune the ranking without touching the logic.
enum ArtistRankingWeights {
    /// MusicBrainz search relevance for the typed name.
    static let musicBrainzRelevance: Double = 0.50
    /// Having a MusicBrainz ID and a disambiguation comment.
    static let musicBrainzIdentity: Double = 0.12
    /// Order in the existing search sources (MusicBrainz and Audius).
    static let searchOrder: Double = 0.10
    /// Matches in the listener's favorites, history and followed artists.
    static let libraryAffinity: Double = 0.14
    /// Catalog depth of a matching Audius account (followers + tracks).
    static let catalogDepth: Double = 0.14
}

/// Pure scoring math for artist ranking, kept separate so it can be tested.
enum ArtistRankingScorer {
    struct Signals: Sendable, Hashable {
        /// MusicBrainz search relevance score, 0...100.
        var musicBrainzScore: Double?
        var hasMBID: Bool = false
        var hasDisambiguation: Bool = false
        /// 0...1, 1 is the first result.
        var searchOrder: Double = 0
        /// 0...1.
        var libraryAffinity: Double = 0
        /// 0...1.
        var catalogDepth: Double = 0
    }

    static func score(_ signals: Signals) -> Double {
        let relevance = clamp((signals.musicBrainzScore ?? 0) / 100)
        let identity = clamp((signals.hasMBID ? 0.6 : 0) + (signals.hasDisambiguation ? 0.4 : 0))
        return relevance * ArtistRankingWeights.musicBrainzRelevance
            + identity * ArtistRankingWeights.musicBrainzIdentity
            + clamp(signals.searchOrder) * ArtistRankingWeights.searchOrder
            + clamp(signals.libraryAffinity) * ArtistRankingWeights.libraryAffinity
            + clamp(signals.catalogDepth) * ArtistRankingWeights.catalogDepth
    }

    static func catalogDepth(followers: Int?, trackCount: Int?) -> Double {
        let followerCount = max(followers ?? 0, 0)
        let tracks = max(trackCount ?? 0, 0)
        let followerScore = clamp(log10(Double(followerCount) + 1) / 5)
        let trackScore = clamp(Double(tracks) / 25)
        return followerScore * 0.5 + trackScore * 0.5
    }

    static func clamp(_ value: Double) -> Double {
        guard value.isFinite else { return 0 }
        return min(max(value, 0), 1)
    }
}

/// Ranked artist results for one search term. `bestMatch` is the top artist;
/// `others` are the remaining candidates with disambiguation details.
struct ArtistSearchRanking: Codable, Hashable, Sendable {
    var bestMatch: Artist?
    var others: [Artist]
    var isFromCache: Bool

    static let empty = ArtistSearchRanking(bestMatch: nil, others: [], isFromCache: false)

    var allArtists: [Artist] {
        var list: [Artist] = []
        if let bestMatch { list.append(bestMatch) }
        list.append(contentsOf: others)
        return list
    }
}

/// Artist search ranking from the public MusicBrainz catalog plus the
/// listener's own library and the Audius catalog.
///
/// MusicBrainz (https://musicbrainz.org) is an open community database with
/// millions of artists, including well-known ones that are not on Audius. For
/// each typed name it returns artists in relevance order with an MBID,
/// disambiguation comment, country, type, active years and genres. No API key
/// is needed. Auralis sends an identifying User-Agent and makes at most one
/// MusicBrainz request per second, as their terms ask.
///
/// Results are cached on disk for 24 hours. If MusicBrainz fails or the device
/// is offline, the newest saved ranking is used; if there is none, Audius
/// results are still ranked. Ranked artists without an Audius account open a
/// profile page that lists any matching songs from the Audius catalog.
actor ArtistCatalogService {
    static let shared = ArtistCatalogService()

    private let session: URLSession
    private let cacheDirectory: URL?
    private var lastMusicBrainzRequest = Date.distantPast

    private static let cacheLifetime: TimeInterval = 86_400
    private static let userAgent = "Auralis/1.0 (https://github.com/elunex73-ship-it/auralis)"
    private static let minimumRelevance: Double = 50

    init(session: URLSession? = nil, cacheDirectory: URL? = Persistence.artistRankingCacheDirectory()) {
        self.cacheDirectory = cacheDirectory
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 10
            configuration.timeoutIntervalForResource = 20
            configuration.waitsForConnectivity = false
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            configuration.urlCache = nil
            configuration.httpCookieStorage = nil
            configuration.httpShouldSetCookies = false
            self.session = URLSession(configuration: configuration)
        }
    }

    // MARK: - Public API

    /// Ranks artists for a query. Never throws: if MusicBrainz fails it falls
    /// back to the saved ranking, or to the Audius results alone.
    func rank(
        query: String,
        audiusArtists: [Artist],
        signals: LibraryArtistSignals = LibraryArtistSignals(),
        limit: Int = 8
    ) async -> ArtistSearchRanking {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2, limit > 0 else { return .empty }

        if let fresh = loadCache(for: trimmed, allowExpired: false) { return fresh }

        guard await waitForMusicBrainzSlot() else { return .empty }
        let brainz = await Self.fetchMusicBrainz(query: trimmed, session: session)
        guard !Task.isCancelled else { return .empty }

        if brainz.isEmpty, let stale = loadCache(for: trimmed, allowExpired: true) {
            return stale
        }

        let ranking = Self.buildRanking(
            query: trimmed,
            audius: audiusArtists,
            musicBrainz: brainz,
            signals: signals,
            limit: limit
        )
        if !brainz.isEmpty, ranking.bestMatch != nil || !ranking.others.isEmpty {
            saveCache(ranking, for: trimmed)
        }
        return ranking
    }

    /// Re-ranks with the saved cache ignored (used by Retry).
    func rerank(
        query: String,
        audiusArtists: [Artist],
        signals: LibraryArtistSignals = LibraryArtistSignals(),
        limit: Int = 8
    ) async -> ArtistSearchRanking {
        if let url = cacheFileURL(for: query) {
            try? FileManager.default.removeItem(at: url)
        }
        return await rank(query: query, audiusArtists: audiusArtists, signals: signals, limit: limit)
    }

    // MARK: - MusicBrainz

    /// MusicBrainz asks clients to make at most one request per second.
    /// Returns false when the task was cancelled while waiting.
    private func waitForMusicBrainzSlot() async -> Bool {
        let elapsed = Date().timeIntervalSince(lastMusicBrainzRequest)
        if elapsed >= 0, elapsed < 1.0 {
            let nanoseconds = UInt64((1.0 - elapsed) * 1_000_000_000)
            do {
                try await Task.sleep(nanoseconds: nanoseconds)
            } catch {
                return false
            }
        }
        guard !Task.isCancelled else { return false }
        lastMusicBrainzRequest = Date()
        return true
    }

    private static func fetchMusicBrainz(query: String, session: URLSession) async -> [MBArtist] {
        let safe = query
            .replacingOccurrences(of: "\"", with: " ")
            .trimmingCharacters(in: .whitespacesAndNewlines)
        guard !safe.isEmpty,
              var components = URLComponents(string: "https://musicbrainz.org/ws/2/artist/")
        else { return [] }
        components.queryItems = [
            URLQueryItem(name: "query", value: "artist:\"\(safe)\""),
            URLQueryItem(name: "fmt", value: "json"),
            URLQueryItem(name: "limit", value: "8")
        ]
        guard let url = components.url else { return [] }

        var request = URLRequest(url: url, timeoutInterval: 10)
        request.httpMethod = "GET"
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return []
            }
            let decoded = try JSONDecoder().decode(MBSearchResponse.self, from: data)
            return decoded.artists ?? []
        } catch {
            return []
        }
    }

    // MARK: - Ranking

    private struct Candidate {
        let key: String
        var name: String
        var audius: Artist? = nil
        var audiusOrder: Int? = nil
        var musicBrainz: MBArtist? = nil
        var musicBrainzOrder: Int? = nil
    }

    /// Combines MusicBrainz, the existing search order, the listener's
    /// library and catalog depth into one score. Pure and static for tests.
    static func buildRanking(
        query: String,
        audius: [Artist],
        musicBrainz: [MBArtist],
        signals: LibraryArtistSignals,
        limit: Int
    ) -> ArtistSearchRanking {
        let queryKey = LyricsMatch.key(query)
        guard !queryKey.isEmpty, limit > 0 else { return .empty }

        var candidates: [Candidate] = []
        var indexByName: [String: Int] = [:]
        var indexByMBID: [String: Int] = [:]

        // Existing search source (Audius) order. Only keep names that relate
        // to the query so unrelated catalog accounts do not dilute results.
        let audiusCount = max(audius.count, 1)
        for (order, artist) in audius.enumerated() {
            let name = artist.displayName
            let key = LyricsMatch.key(LyricsMatch.leadArtist(name))
            guard !key.isEmpty else { continue }
            let relevant = key.contains(queryKey) || queryKey.contains(key)
                || SpotifyTrackMatcher.titleSimilarity(name, query) >= 0.75
            guard relevant else { continue }
            if let existing = indexByName[key] {
                if candidates[existing].audius == nil {
                    candidates[existing].audius = artist
                    candidates[existing].audiusOrder = order
                }
            } else {
                indexByName[key] = candidates.count
                candidates.append(Candidate(
                    key: key,
                    name: name,
                    audius: artist,
                    audiusOrder: order
                ))
            }
        }

        // MusicBrainz relevance order. Low-scoring matches for unrelated
        // names are dropped.
        let brainzCount = max(musicBrainz.count, 1)
        for (order, item) in musicBrainz.enumerated() {
            if let score = item.score.map({ Double($0) }), score < minimumRelevance { continue }
            guard let rawName = item.name else { continue }
            let name = rawName.trimmingCharacters(in: .whitespacesAndNewlines)
            let key = LyricsMatch.key(name)
            guard !key.isEmpty else { continue }
            let mbid = trimmed(item.id)
            let existing = indexByName[key] ?? mbid.flatMap { indexByMBID[$0] }
            if let index = existing {
                if candidates[index].musicBrainz == nil {
                    candidates[index].musicBrainz = item
                    candidates[index].musicBrainzOrder = order
                }
                if let mbid { indexByMBID[mbid] = index }
            } else {
                let index = candidates.count
                candidates.append(Candidate(
                    key: key,
                    name: name,
                    musicBrainz: item,
                    musicBrainzOrder: order
                ))
                indexByName[key] = index
                if let mbid { indexByMBID[mbid] = index }
            }
        }

        guard !candidates.isEmpty else { return .empty }

        var scored: [(artist: Artist, score: Double)] = []
        scored.reserveCapacity(candidates.count)
        for candidate in candidates {
            let mbid = trimmed(candidate.musicBrainz?.id)
            let disambiguation = trimmed(candidate.musicBrainz?.disambiguation)
            let brainzOrderScore = candidate.musicBrainzOrder.map { 1 - Double($0) / Double(brainzCount) } ?? 0
            let audiusOrderScore = candidate.audiusOrder.map { 1 - Double($0) / Double(audiusCount) } ?? 0
            let searchOrder = max(brainzOrderScore, audiusOrderScore)

            let scoreSignals = ArtistRankingScorer.Signals(
                musicBrainzScore: candidate.musicBrainz?.score.map { Double($0) },
                hasMBID: mbid != nil,
                hasDisambiguation: disambiguation != nil,
                searchOrder: searchOrder,
                libraryAffinity: signals.score(for: candidate.name),
                catalogDepth: ArtistRankingScorer.catalogDepth(
                    followers: candidate.audius?.followerCount,
                    trackCount: candidate.audius?.trackCount
                )
            )
            let artist = makeArtist(candidate: candidate, mbid: mbid, disambiguation: disambiguation)
            scored.append((artist, ArtistRankingScorer.score(scoreSignals)))
        }

        scored.sort { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.artist.displayName.localizedCaseInsensitiveCompare(rhs.artist.displayName) == .orderedAscending
        }

        let limited = Array(scored.prefix(limit))
        guard let first = limited.first else { return .empty }
        return ArtistSearchRanking(
            bestMatch: first.artist,
            others: limited.dropFirst().map(\.artist),
            isFromCache: false
        )
    }

    private static func makeArtist(candidate: Candidate, mbid: String?, disambiguation: String?) -> Artist {
        let brainz = candidate.musicBrainz
        let country = trimmed(brainz?.country)
        let lifeSpan = lifeSpanText(begin: brainz?.lifeSpan?.begin, end: brainz?.lifeSpan?.end)
        let brainzURL = mbid.flatMap { URL(string: "https://musicbrainz.org/artist/\($0)") }
        let genres = mergedGenres(brainz: brainz?.genres ?? brainz?.tags ?? [])

        if let audius = candidate.audius {
            return Artist(
                id: audius.id,
                name: audius.name,
                handle: audius.handle,
                avatarURLs: audius.avatarURLs,
                bannerURLs: audius.bannerURLs,
                bio: audius.bio,
                followerCount: audius.followerCount,
                trackCount: audius.trackCount,
                permalink: audius.permalink ?? brainzURL,
                musicBrainzID: mbid,
                disambiguation: disambiguation,
                country: country,
                lifeSpan: lifeSpan,
                genres: genres,
                isExternal: false
            )
        }

        return Artist(
            id: "rank:\(mbid ?? candidate.key)",
            name: candidate.name,
            handle: nil,
            avatarURLs: [],
            bannerURLs: [],
            bio: nil,
            followerCount: nil,
            trackCount: nil,
            permalink: brainzURL,
            musicBrainzID: mbid,
            disambiguation: disambiguation,
            country: country,
            lifeSpan: lifeSpan,
            genres: genres,
            isExternal: true
        )
    }

    // MARK: - Helpers

    private static func trimmed(_ value: String?) -> String? {
        guard let value else { return nil }
        let result = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return result.isEmpty ? nil : result
    }

    private static func lifeSpanText(begin: String?, end: String?) -> String? {
        let start = year(begin)
        let finish = year(end)
        guard start != nil || finish != nil else { return nil }
        return "\(start ?? "")–\(finish ?? "present")"
    }

    private static func year(_ raw: String?) -> String? {
        guard let value = trimmed(raw) else { return nil }
        guard value.count >= 4 else { return value }
        let prefix = String(value.prefix(4))
        return prefix.allSatisfy(\.isNumber) ? prefix : value
    }

    private static func mergedGenres(brainz: [MBArtist.MBTag]) -> [String]? {
        var merged: [String] = []
        for tag in brainz {
            guard let name = trimmed(tag.name) else { continue }
            if merged.contains(where: { $0.caseInsensitiveCompare(name) == .orderedSame }) { continue }
            merged.append(name)
            if merged.count >= 4 { break }
        }
        return merged.isEmpty ? nil : merged
    }

    // MARK: - Cache

    private struct CacheEntry: Codable, Sendable {
        let updatedAt: Date
        let ranking: ArtistSearchRanking
    }

    private func cacheFileURL(for query: String) -> URL? {
        guard let cacheDirectory else { return nil }
        let normalized = query.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
        let digest = SHA256.hash(data: Data(normalized.utf8))
        let hex = digest.map { String(format: "%02x", $0) }.joined().prefix(32)
        return cacheDirectory.appendingPathComponent("rank-\(hex).json", isDirectory: false)
    }

    private func loadCache(for query: String, allowExpired: Bool) -> ArtistSearchRanking? {
        guard let url = cacheFileURL(for: query),
              let data = try? Data(contentsOf: url)
        else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        guard let entry = try? decoder.decode(CacheEntry.self, from: data) else { return nil }
        if !allowExpired, Date().timeIntervalSince(entry.updatedAt) >= Self.cacheLifetime {
            return nil
        }
        var ranking = entry.ranking
        ranking.isFromCache = true
        return ranking
    }

    private func saveCache(_ ranking: ArtistSearchRanking, for query: String) {
        guard let directory = cacheDirectory, let url = cacheFileURL(for: query) else { return }
        var stored = ranking
        stored.isFromCache = false
        let entry = CacheEntry(updatedAt: Date(), ranking: stored)
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(entry) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: url, options: [.atomic])
    }

    // MARK: - DTOs

    struct MBSearchResponse: Decodable, Sendable {
        let artists: [MBArtist]?
    }

    struct MBArtist: Codable, Sendable {
        let id: String?
        let name: String?
        let score: Int?
        let country: String?
        let type: String?
        let disambiguation: String?
        let lifeSpan: MBLifeSpan?
        let tags: [MBTag]?
        let genres: [MBTag]?

        enum CodingKeys: String, CodingKey {
            case id, name, score, country, type, disambiguation, tags, genres
            case lifeSpan = "life-span"
        }

        struct MBLifeSpan: Codable, Sendable {
            let begin: String?
            let end: String?
        }

        struct MBTag: Codable, Sendable {
            let name: String?
        }
    }
}
