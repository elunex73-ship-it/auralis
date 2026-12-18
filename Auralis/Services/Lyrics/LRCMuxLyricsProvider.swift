import Foundation

/// LRCMux (https://lrcmux.dev) is an open-source lyric aggregator (MIT code)
/// with a public instance. Its docs require a User-Agent that names the app
/// and contact, and rate limiting is 60 requests per minute (10 burst).
/// Timings are returned in milliseconds. Source names (Deezer, KuGou, YouTube
/// Music) are shown with the lyric because lrcmux aggregates their data.
struct LRCMuxLyricsProvider: LyricsProvider {
    let id: LyricsProviderID = .lrcmux
    private let client: LyricsHTTPClient

    init(client: LyricsHTTPClient = .shared) {
        self.client = client
    }

    func lyrics(for track: Track) async throws -> Lyrics {
        let roundedDuration = track.duration.isFinite ? Int(track.duration.rounded()) : 0
        let durationValid = track.duration.isFinite && (1...3600).contains(roundedDuration)

        do {
            let payload = try await fetch(track: track, duration: durationValid ? roundedDuration : nil)
            return try makeLyrics(from: payload, track: track)
        } catch LyricsProviderError.notFound {
            // Some recordings are stored without a length or with a slightly
            // different one. Try once more without the duration.
            guard durationValid else { throw LyricsProviderError.notFound }
            let payload = try await fetch(track: track, duration: nil)
            return try makeLyrics(from: payload, track: track)
        }
    }

    private func fetch(track: Track, duration: Int?) async throws -> Payload {
        var components = URLComponents(string: "https://api.lrcmux.dev/get")
        var items = [
            URLQueryItem(name: "artist", value: track.artistName),
            URLQueryItem(name: "title", value: track.displayTitle),
            URLQueryItem(name: "format", value: "json")
        ]
        if let duration {
            items.append(URLQueryItem(name: "duration", value: String(duration)))
        }
        components?.queryItems = items
        guard let url = components?.url else { throw LyricsProviderError.invalidResponse }

        let response = try await client.get(url)
        do {
            return try JSONDecoder().decode(Payload.self, from: response.data)
        } catch {
            throw LyricsProviderError.decoding
        }
    }

    // MARK: - Response model

    private struct Payload: Decodable {
        let track: TrackInfo?
        let meta: Meta?
        let lines: [Line]?
    }

    private struct TrackInfo: Decodable {
        let title: String?
        let artist: String?
        let album: String?
        let duration: Double?
    }

    private struct Meta: Decodable {
        let source: Source?
        let level: String?
        let instrumental: Bool?
    }

    private struct Source: Decodable {
        let id: String?
        let name: String?
        let url: String?
    }

    private struct Line: Decodable {
        let text: String?
        let start: Double?
        let end: Double?
        let words: [Word]?
    }

    private struct Word: Decodable {
        let text: String?
        let start: Double?
        let end: Double?
    }

    // MARK: - Building lyrics

    private func makeLyrics(from payload: Payload, track: Track) throws -> Lyrics {
        let meta = payload.meta
        let title = clean(payload.track?.title) ?? track.displayTitle
        let artist = clean(payload.track?.artist) ?? track.artistName
        let album = clean(payload.track?.album)
        let rawDuration = payload.track?.duration ?? track.duration
        let effectiveDuration = rawDuration.isFinite && rawDuration > 0 ? rawDuration : track.duration

        let upstreamName = clean(meta?.source?.name)
        let upstreamURL = meta?.source?.url.flatMap { clean($0) }.flatMap { URL(string: $0) }
        let creditText: String
        if let upstreamName {
            creditText = "Lyrics via lrcmux · Source: \(upstreamName)"
        } else {
            creditText = "Lyrics via lrcmux"
        }
        let source = LyricsSourceInfo(
            providerID: .lrcmux,
            providerName: "LRCMux",
            providerHomepage: LyricsProviderID.lrcmux.homepage,
            resultURL: nil,
            upstreamName: upstreamName,
            upstreamURL: upstreamURL,
            creditText: creditText
        )

        if meta?.instrumental == true {
            return Lyrics(
                trackTitle: title,
                artistName: artist,
                albumName: album,
                duration: effectiveDuration,
                lines: [],
                isInstrumental: true,
                language: nil,
                source: source,
                contributors: []
            )
        }

        let rawLines = payload.lines ?? []
        var timedLines: [LyricsLine] = []
        var plainFallback: [LyricsLine] = []

        for rawLine in rawLines {
            let lineText = clean(rawLine.text) ?? ""
            guard let startMs = rawLine.start, startMs.isFinite, startMs >= 0 else {
                if !lineText.isEmpty {
                    plainFallback.append(LyricsLine(text: lineText, startTime: 0, endTime: 0))
                }
                continue
            }
            let start = startMs / 1000

            let rawWords = (rawLine.words ?? []).filter { word in
                guard let wordStart = word.start, wordStart.isFinite, wordStart >= 0 else { return false }
                return !(clean(word.text) ?? "").isEmpty
            }
            let explicitLineEnd: TimeInterval? = {
                guard let endMs = rawLine.end, endMs.isFinite, endMs / 1000 > start else { return nil }
                return endMs / 1000
            }()

            var builtWords: [LyricsWord] = []
            for (index, rawWord) in rawWords.enumerated() {
                guard let wordStartMs = rawWord.start else { continue }
                let wordStart = wordStartMs / 1000
                guard let wordText = clean(rawWord.text) else { continue }

                var wordEnd: TimeInterval?
                if let endMs = rawWord.end, endMs.isFinite, endMs / 1000 > wordStart {
                    wordEnd = endMs / 1000
                }
                if wordEnd == nil, index + 1 < rawWords.count {
                    let nextStart = rawWords[(index + 1)...]
                        .compactMap(\.start)
                        .first(where: { $0 > wordStartMs })
                    if let nextStart {
                        wordEnd = nextStart / 1000
                    }
                }
                if wordEnd == nil, let explicitLineEnd {
                    wordEnd = explicitLineEnd
                }
                let end = wordEnd ?? (wordStart + 0.35)
                builtWords.append(
                    LyricsWord(
                        text: wordText,
                        startTime: wordStart,
                        endTime: max(end, wordStart + 0.05)
                    )
                )
            }

            var text = lineText
            if text.isEmpty, !builtWords.isEmpty {
                text = builtWords.map(\.text).joined(separator: " ")
            }
            guard !text.isEmpty else { continue }

            let lineEnd = explicitLineEnd ?? builtWords.last.map { max($0.endTime, start + 0.05) } ?? (start + 3)
            timedLines.append(
                LyricsLine(
                    text: text,
                    startTime: start,
                    endTime: max(lineEnd, start + 0.05),
                    words: builtWords
                )
            )
        }

        if timedLines.isEmpty {
            if !plainFallback.isEmpty {
                return Lyrics(
                    trackTitle: title,
                    artistName: artist,
                    albumName: album,
                    duration: effectiveDuration,
                    lines: plainFallback,
                    isInstrumental: false,
                    language: nil,
                    source: source,
                    contributors: []
                )
            }
            throw LyricsProviderError.notFound
        }

        timedLines.sort { $0.startTime < $1.startTime }
        return Lyrics(
            trackTitle: title,
            artistName: artist,
            albumName: album,
            duration: effectiveDuration,
            lines: timedLines,
            isInstrumental: false,
            language: nil,
            source: source,
            contributors: []
        )
    }

    private func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let normalized = value
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
        return normalized.isEmpty ? nil : normalized
    }
}
