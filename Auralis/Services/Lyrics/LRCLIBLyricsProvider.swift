import Foundation

/// LRCLIB (https://lrclib.net) is an open, community-run lyric database.
/// Its terms allow any app, including commercial apps, to use the API when the
/// client identifies itself with a User-Agent and caches results. This
/// provider queries `/api/get` by artist, title and duration, then falls back
/// to `/api/search` (max 20 results) with several tolerant queries and picks
/// the best timed match, including plain unsynced lyrics.
struct LRCLIBLyricsProvider: LyricsProvider {
    let id: LyricsProviderID = .lrclib
    private let client: LyricsHTTPClient

    init(client: LyricsHTTPClient = .shared) {
        self.client = client
    }

    struct SearchAttempt: Sendable, Equatable {
        let trackName: String?
        let artistName: String?
        let q: String?
    }

    func lyrics(for track: Track) async throws -> Lyrics {
        let roundedDuration = track.duration.isFinite ? Int(track.duration.rounded()) : 0
        let durationValid = track.duration.isFinite && (1...3600).contains(roundedDuration)

        var record: Record?
        if durationValid {
            do {
                record = try await fetchExact(track: track, duration: roundedDuration)
            } catch LyricsProviderError.notFound {
                record = nil
            } catch let error as LyricsProviderError {
                if case .http(let status) = error, status == 400 {
                    record = nil
                } else if case .offline = error {
                    throw error
                } else if case .rateLimited = error {
                    throw error
                }
            }
        }

        if let record, let lyrics = makeLyrics(from: record, track: track) {
            return lyrics
        }
        return try await search(track: track)
    }

    // MARK: - Requests

    private func fetchExact(track: Track, duration: Int) async throws -> Record {
        var components = URLComponents(string: "https://lrclib.net/api/get")
        components?.queryItems = [
            URLQueryItem(name: "artist_name", value: track.artistName),
            URLQueryItem(name: "track_name", value: track.displayTitle),
            URLQueryItem(name: "duration", value: String(duration))
        ]
        guard let url = components?.url else { throw LyricsProviderError.invalidResponse }
        let response = try await client.get(url)
        do {
            return try JSONDecoder().decode(Record.self, from: response.data)
        } catch {
            throw LyricsProviderError.decoding
        }
    }

    /// Search queries tried in order: strict title + artist, title without
    /// qualifiers, a general query, then a title-only query.
    static func searchAttempts(for track: Track) -> [SearchAttempt] {
        let title = track.displayTitle
        let core = LyricsMatch.coreTitle(title)
        let lead = LyricsMatch.leadArtist(track.artistName)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        var attempts: [SearchAttempt] = [
            SearchAttempt(trackName: title, artistName: track.artistName, q: nil)
        ]
        if core.caseInsensitiveCompare(title) != .orderedSame, !core.isEmpty {
            attempts.append(SearchAttempt(trackName: core, artistName: track.artistName, q: nil))
        }
        if !lead.isEmpty {
            attempts.append(SearchAttempt(trackName: nil, artistName: nil, q: "\(title) \(lead)"))
            if core.caseInsensitiveCompare(title) != .orderedSame, !core.isEmpty {
                attempts.append(SearchAttempt(trackName: nil, artistName: nil, q: "\(core) \(lead)"))
            }
        }
        if !core.isEmpty {
            attempts.append(SearchAttempt(trackName: core, artistName: nil, q: nil))
        }
        return attempts
    }

    private func search(track: Track) async throws -> Lyrics {
        var lastError: LyricsProviderError?
        for attempt in Self.searchAttempts(for: track) {
            var components = URLComponents(string: "https://lrclib.net/api/search")
            var items: [URLQueryItem] = []
            if let trackName = attempt.trackName {
                items.append(URLQueryItem(name: "track_name", value: trackName))
            }
            if let artistName = attempt.artistName {
                items.append(URLQueryItem(name: "artist_name", value: artistName))
            }
            if let q = attempt.q {
                items.append(URLQueryItem(name: "q", value: q))
            }
            guard !items.isEmpty, let url = components?.url else { continue }

            do {
                let response = try await client.get(url)
                let records: [Record]
                do {
                    records = try JSONDecoder().decode([Record].self, from: response.data)
                } catch {
                    throw LyricsProviderError.decoding
                }
                let candidates = records.compactMap { record -> Lyrics? in
                    guard isRelevant(record: record, track: track) else { return nil }
                    return makeLyrics(from: record, track: track)
                }
                if let best = Self.bestCandidate(candidates, targetDuration: track.duration) {
                    return best
                }
            } catch let error as LyricsProviderError {
                switch error {
                case .notFound:
                    continue
                case .offline, .rateLimited:
                    throw error
                default:
                    lastError = error
                    continue
                }
            }
        }
        if let lastError { throw lastError }
        throw LyricsProviderError.notFound
    }

    // MARK: - Record to lyrics

    private struct Record: Decodable {
        let id: Int?
        let trackName: String?
        let artistName: String?
        let albumName: String?
        let duration: Double?
        let instrumental: Bool?
        let plainLyrics: String?
        let syncedLyrics: String?
        let lyricsfile: String?
    }

    private func makeLyrics(from record: Record, track: Track) -> Lyrics? {
        let source = LyricsSourceInfo(
            providerID: .lrclib,
            providerName: "LRCLIB",
            providerHomepage: LyricsProviderID.lrclib.homepage
        )
        let title = clean(record.trackName) ?? track.displayTitle
        let artist = clean(record.artistName) ?? track.artistName
        let album = clean(record.albumName)
        let rawDuration = record.duration ?? track.duration
        let effectiveDuration = rawDuration.isFinite && rawDuration > 0 ? rawDuration : track.duration

        func build(
            lines: [LyricsLine],
            instrumental: Bool,
            language: String?,
            contributors: [LyricsContributor] = []
        ) -> Lyrics {
            Lyrics(
                trackTitle: title,
                artistName: artist,
                albumName: album,
                duration: effectiveDuration,
                lines: lines,
                isInstrumental: instrumental,
                language: language,
                source: source,
                contributors: contributors
            )
        }

        // 1. Lyricsfile YAML: line and word timing, and instrumental metadata.
        if let yaml = record.lyricsfile, !yaml.isEmpty,
           let parsed = LyricsfileParser.parse(yaml, duration: effectiveDuration) {
            if parsed.isInstrumental {
                return build(lines: [], instrumental: true, language: parsed.language)
            }
            if !parsed.lines.isEmpty {
                return build(lines: parsed.lines, instrumental: false, language: parsed.language)
            }
        }

        if record.instrumental == true {
            return build(lines: [], instrumental: true, language: nil)
        }

        // 2. Classic LRC line timing. Lines without timestamps are rejected.
        if let synced = record.syncedLyrics, !synced.isEmpty {
            let lines = LRCParser.parse(synced, duration: effectiveDuration)
            if !lines.isEmpty {
                return build(lines: lines, instrumental: false, language: nil)
            }
        }

        // 3. Plain, unsynced text as the last resort.
        if let plain = record.plainLyrics, !plain.isEmpty {
            let lines = Lyrics.plainLines(from: plain)
            if !lines.isEmpty {
                return build(lines: lines, instrumental: false, language: nil)
            }
        }
        return nil
    }

    /// Rejects records for a different song when a tolerant query is used.
    private func isRelevant(record: Record, track: Track) -> Bool {
        let recordTitle = clean(record.trackName) ?? track.displayTitle
        let titleScore = SpotifyTrackMatcher.titleSimilarity(recordTitle, track.displayTitle)
        guard titleScore >= 0.7 else { return false }

        let recordArtist = clean(record.artistName) ?? ""
        guard !recordArtist.isEmpty, !track.artistName.isEmpty else { return true }
        let artistScore = SpotifyTrackMatcher.artistSimilarity(
            songArtists: [track.artistName],
            trackArtist: recordArtist
        )
        if artistScore >= 1 { return true }

        // A different credit is only accepted when the title is exact and the
        // length is very close (for example "Artist feat. X" vs "Artist").
        guard titleScore >= 0.95 else { return false }
        guard let recordDuration = record.duration,
              recordDuration.isFinite, recordDuration > 0,
              track.duration.isFinite, track.duration > 0
        else { return false }
        return abs(recordDuration - track.duration) <= 3
    }

    static func candidateRank(_ lyrics: Lyrics) -> Int {
        if lyrics.isInstrumental { return 2 }
        switch lyrics.syncQuality {
        case .word: return 4
        case .line: return 3
        case .unsynced: return lyrics.lines.isEmpty ? 0 : 1
        }
    }

    /// Best lyric first: word timing, then line timing, then instrumental,
    /// then plain text; ties go to the closest length.
    static func bestCandidate(_ candidates: [Lyrics], targetDuration: TimeInterval) -> Lyrics? {
        let sorted = candidates.sorted { lhs, rhs in
            let lhsRank = candidateRank(lhs)
            let rhsRank = candidateRank(rhs)
            if lhsRank != rhsRank { return lhsRank > rhsRank }
            if targetDuration.isFinite, targetDuration > 0 {
                let lhsDelta = abs(lhs.duration - targetDuration)
                let rhsDelta = abs(rhs.duration - targetDuration)
                if lhsDelta != rhsDelta { return lhsDelta < rhsDelta }
            }
            return false
        }
        return sorted.first
    }

    private func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
