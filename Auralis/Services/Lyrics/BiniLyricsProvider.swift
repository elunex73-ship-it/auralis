import Foundation

/// BiniLyrics (lrc.red): Apple Music style TTML lyrics with word or line
/// timing. Ported from the reference Spotify mod's BiniLyrics source. The
/// search answers with TTML links; Auralis asks by title, artist and duration
/// only, retries without the duration when needed, and prefers a word-timed
/// result near the song length.
struct BiniLyricsProvider: LyricsProvider {
    let id: LyricsProviderID = .bini
    private let client: LyricsHTTPClient

    init(client: LyricsHTTPClient = .shared) {
        self.client = client
    }

    private struct SearchResponse: Decodable {
        let results: [ResultItem]?
    }

    private struct ResultItem: Decodable {
        let lyricsUrl: String?
        let duration: Double?
        let timing_type: String?
    }

    func lyrics(for track: Track) async throws -> Lyrics {
        let title = track.displayTitle
        let artist = track.artistName
        guard !title.isEmpty, !artist.isEmpty else { throw LyricsProviderError.notFound }

        let target = track.duration.isFinite && track.duration > 0 ? Int(track.duration.rounded()) : 0

        var results = try await search(track: track, includeDuration: target > 0)
        var chosen = bestResult(in: results, targetSeconds: target)
        if chosen == nil, target > 0 {
            // The service may filter by duration too strictly. Ask again
            // without it and pick by title, artist and length here.
            results = try await search(track: track, includeDuration: false)
            chosen = bestResult(in: results, targetSeconds: target)
        }

        guard let chosen,
              let lyricsString = chosen.lyricsUrl,
              let lyricsURL = URL(string: lyricsString)
        else {
            throw LyricsProviderError.notFound
        }

        let ttml = try await client.getText(lyricsURL, headers: ["Referer": "https://lrc.red/"])
        guard let parsed = TTMLParser.parse(ttml), !parsed.lines.isEmpty else {
            throw LyricsProviderError.notFound
        }

        let contributors = parsed.authorLogins.map {
            LyricsContributor(
                name: $0,
                role: "Lyrics contributor",
                url: URL(string: "https://github.com/\($0)")
            )
        }
        let effectiveDuration = target > 0 ? track.duration : (chosen.duration ?? track.duration)
        return Lyrics(
            trackTitle: title,
            artistName: artist,
            albumName: nil,
            duration: effectiveDuration,
            lines: parsed.lines,
            isInstrumental: false,
            language: parsed.language,
            source: LyricsSourceInfo(
                providerID: .bini,
                providerName: "BiniLyrics",
                providerHomepage: LyricsProviderID.bini.homepage,
                resultURL: lyricsURL,
                creditText: "Lyrics from BiniLyrics (lrc.red)"
            ),
            contributors: contributors
        )
    }

    private func search(track: Track, includeDuration: Bool) async throws -> [ResultItem] {
        var components = URLComponents(string: "https://lyrics-api.binimum.org/")
        var items = [
            URLQueryItem(name: "track", value: track.displayTitle),
            URLQueryItem(name: "artist", value: track.artistName)
        ]
        let target = track.duration.isFinite && track.duration > 0 ? Int(track.duration.rounded()) : 0
        if includeDuration, target > 0 {
            items.append(URLQueryItem(name: "duration", value: String(target)))
        }
        components?.queryItems = items
        guard let url = components?.url else { throw LyricsProviderError.invalidResponse }

        let response = try await client.get(url, accept: "application/json", headers: ["Referer": "https://lrc.red/"])
        do {
            let decoded = try JSONDecoder().decode(SearchResponse.self, from: response.data)
            return decoded.results ?? []
        } catch {
            throw LyricsProviderError.decoding
        }
    }

    /// Prefers word timing within 4 seconds of the song length, then line
    /// timing within 4 seconds, then any word-timed result, then the closest.
    private func bestResult(in results: [ResultItem], targetSeconds: Int) -> ResultItem? {
        var best: ResultItem?
        var bestScore = Int.max

        for item in results {
            guard let link = item.lyricsUrl, !link.isEmpty else { continue }
            let length = item.duration.map { Int($0.rounded()) } ?? 0
            let offset = (targetSeconds > 0 && length > 0) ? abs(length - targetSeconds) : 0
            let wordTimed = item.timing_type == "word"
            let near = targetSeconds == 0 || length == 0 || offset <= 4

            let score: Int
            if wordTimed && near {
                score = offset
            } else if near {
                score = 100 + offset
            } else if wordTimed {
                score = 200 + offset
            } else {
                score = 300 + offset
            }

            if score < bestScore {
                best = item
                bestScore = score
            }
        }
        return best
    }
}
