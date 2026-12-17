import Foundation

/// LRCLIB (https://lrclib.net) is an open, community-run lyric database.
/// Its terms allow any app, including commercial apps, to use the API when the
/// client identifies itself with a User-Agent and caches results. This
/// provider queries `/api/get` by artist, title and duration, then falls back
/// to `/api/search` (max 20 results) and picks the closest match.
struct LRCLIBLyricsProvider: LyricsProvider {
    let id: LyricsProviderID = .lrclib
    private let client: LyricsHTTPClient

    init(client: LyricsHTTPClient = .shared) {
        self.client = client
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
                } else {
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

    private func search(track: Track) async throws -> Lyrics {
        var components = URLComponents(string: "https://lrclib.net/api/search")
        components?.queryItems = [
            URLQueryItem(name: "track_name", value: track.displayTitle),
            URLQueryItem(name: "artist_name", value: track.artistName)
        ]
        guard let url = components?.url else { throw LyricsProviderError.invalidResponse }
        let response = try await client.get(url)
        let records: [Record]
        do {
            records = try JSONDecoder().decode([Record].self, from: response.data)
        } catch {
            throw LyricsProviderError.decoding
        }

        let candidates = records.compactMap { makeLyrics(from: $0, track: track) }
        guard !candidates.isEmpty else { throw LyricsProviderError.notFound }

        let target = track.duration
        let sorted = candidates.sorted { lhs, rhs in
            let lhsRank = candidateRank(lhs)
            let rhsRank = candidateRank(rhs)
            if lhsRank != rhsRank { return lhsRank > rhsRank }
            if target.isFinite, target > 0 {
                let lhsDelta = abs(lhs.duration - target)
                let rhsDelta = abs(rhs.duration - target)
                if lhsDelta != rhsDelta { return lhsDelta < rhsDelta }
            }
            return false
        }
        guard let best = sorted.first else { throw LyricsProviderError.notFound }
        return best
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

    private func candidateRank(_ lyrics: Lyrics) -> Int {
        if lyrics.isInstrumental { return 2 }
        switch lyrics.syncQuality {
        case .word: return 3
        case .line: return 2
        case .unsynced: return lyrics.lines.isEmpty ? 0 : 1
        }
    }

    private func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
