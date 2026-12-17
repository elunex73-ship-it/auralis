import Foundation

/// BiniLyrics (lrc.red): Apple Music style TTML lyrics with word or line
/// timing. Ported from the reference Spotify mod's BiniLyrics source. The
/// search answers with TTML links; Auralis asks by title, artist and duration
/// only and keeps the best result within 4 seconds of the song length.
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

        var components = URLComponents(string: "https://lyrics-api.binimum.org/")
        var items = [
            URLQueryItem(name: "track", value: title),
            URLQueryItem(name: "artist", value: artist)
        ]
        let target = track.duration.isFinite && track.duration > 0 ? Int(track.duration.rounded()) : 0
        if target > 0 {
            items.append(URLQueryItem(name: "duration", value: String(target)))
        }
        components?.queryItems = items
        guard let url = components?.url else { throw LyricsProviderError.invalidResponse }

        let response = try await client.get(url, accept: "application/json", headers: ["Referer": "https://lrc.red/"])
        let decoded: SearchResponse
        do {
            decoded = try JSONDecoder().decode(SearchResponse.self, from: response.data)
        } catch {
            throw LyricsProviderError.decoding
        }

        guard let chosen = bestResult(in: decoded.results ?? [], targetSeconds: target),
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

    /// Word timing wins over line timing, then the closest length.
    private func bestResult(in results: [ResultItem], targetSeconds: Int) -> ResultItem? {
        var best: ResultItem?
        var bestWordTimed = false
        var bestOffset = Int.max

        for item in results {
            guard let link = item.lyricsUrl, !link.isEmpty else { continue }
            let length = item.duration.map { Int($0.rounded()) } ?? 0
            let offset = (targetSeconds > 0 && length > 0) ? abs(length - targetSeconds) : 0
            if targetSeconds > 0, length > 0, offset > 4 { continue }
            let wordTimed = item.timing_type == "word"
            if best != nil {
                if !(wordTimed && !bestWordTimed), (bestWordTimed != wordTimed || offset >= bestOffset) {
                    continue
                }
            }
            best = item
            bestWordTimed = wordTimed
            bestOffset = offset
        }
        return best
    }
}
