import Foundation

/// NetEase Cloud Music: word timing (YRC) for many songs that other sources
/// only time by line, with its plain line-timed LRC as a fallback. Ported from
/// the reference Spotify mod's NetEase source. A recording is only used when
/// its artist and length agree with the track (within 5 seconds). The search
/// falls back to a title-only query when the artist name differs.
struct NetEaseLyricsProvider: LyricsProvider {
    let id: LyricsProviderID = .netease
    private let client: LyricsHTTPClient

    init(client: LyricsHTTPClient = .shared) {
        self.client = client
    }

    private struct SearchResponse: Decodable {
        let result: SearchResult?
    }

    private struct SearchResult: Decodable {
        let songs: [Song]?
    }

    private struct Song: Decodable {
        let id: Int?
        let name: String?
        let duration: Int?
        let artists: [ArtistRef]?
        let ar: [ArtistRef]?
    }

    private struct ArtistRef: Decodable {
        let name: String?
    }

    private struct LyricResponse: Decodable {
        let yrc: LyricText?
        let lrc: LyricText?
    }

    private struct LyricText: Decodable {
        let lyric: String?
    }

    func lyrics(for track: Track) async throws -> Lyrics {
        let title = track.displayTitle
        let lead = LyricsMatch.leadArtist(track.artistName)
        let seconds = track.duration.isFinite ? Int(track.duration.rounded()) : 0
        guard !title.isEmpty, !LyricsMatch.key(lead).isEmpty else {
            throw LyricsProviderError.notFound
        }

        let headers = ["Referer": "https://music.163.com"]
        let core = LyricsMatch.coreTitle(title)
        var queries = ["\(title) \(lead)", title]
        if core.caseInsensitiveCompare(title) != .orderedSame, !core.isEmpty {
            queries.append("\(core) \(lead)")
        }

        var fitting: [(song: Song, offset: Int)] = []
        var lastError: LyricsProviderError?
        for query in queries {
            var components = URLComponents(string: "https://music.163.com/api/search/get")
            components?.queryItems = [
                URLQueryItem(name: "s", value: query),
                URLQueryItem(name: "type", value: "1"),
                URLQueryItem(name: "limit", value: "10")
            ]
            guard let searchURL = components?.url else { throw LyricsProviderError.invalidResponse }

            do {
                let searchResponse = try await client.get(searchURL, headers: headers)
                let decoded: SearchResponse
                do {
                    decoded = try JSONDecoder().decode(SearchResponse.self, from: searchResponse.data)
                } catch {
                    throw LyricsProviderError.decoding
                }
                fitting = Self.fittingSongs(decoded.result?.songs ?? [], track: track, seconds: seconds)
                if !fitting.isEmpty { break }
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

        if fitting.isEmpty, let lastError { throw lastError }
        guard !fitting.isEmpty else { throw LyricsProviderError.notFound }
        fitting.sort { $0.offset < $1.offset }

        for candidate in fitting.prefix(3) {
            guard let songID = candidate.song.id else { continue }
            var lyricComponents = URLComponents(string: "https://music.163.com/api/song/lyric/v1")
            lyricComponents?.queryItems = [
                URLQueryItem(name: "id", value: String(songID)),
                URLQueryItem(name: "lv", value: "1"),
                URLQueryItem(name: "yv", value: "1"),
                URLQueryItem(name: "tv", value: "-1")
            ]
            guard let lyricURL = lyricComponents?.url else { continue }
            let lyricResponse: LyricsHTTPResponse
            do {
                lyricResponse = try await client.get(lyricURL, headers: headers)
            } catch let error as LyricsProviderError {
                switch error {
                case .offline, .rateLimited:
                    throw error
                default:
                    continue
                }
            }
            guard let lyric = try? JSONDecoder().decode(LyricResponse.self, from: lyricResponse.data) else {
                continue
            }

            if let yrc = lyric.yrc?.lyric, !yrc.isEmpty {
                let lines = TimedPieceParser.parse(yrc, krc: false)
                if !lines.isEmpty {
                    return makeLyrics(track: track, lines: lines)
                }
            }
            if let lrc = lyric.lrc?.lyric, !lrc.isEmpty {
                let lines = LRCParser.parse(lrc, duration: track.duration)
                if !lines.isEmpty {
                    return makeLyrics(track: track, lines: lines)
                }
                let plain = Lyrics.plainLines(from: lrc)
                if !plain.isEmpty {
                    return makeLyrics(track: track, lines: plain)
                }
            }
        }

        throw LyricsProviderError.notFound
    }

    /// Songs whose credited artist and length agree with the track.
    private static func fittingSongs(_ songs: [Song], track: Track, seconds: Int) -> [(song: Song, offset: Int)] {
        var fitting: [(song: Song, offset: Int)] = []
        for song in songs {
            guard song.id != nil else { continue }
            let credited = (song.artists ?? song.ar ?? []).compactMap(\.name)
            let artistMatches = credited.contains { LyricsMatch.sameArtist($0, track.artistName) }
            guard artistMatches else { continue }
            let length = LyricsMatch.seconds(fromMillis: song.duration ?? 0)
            if seconds > 0, length > 0, abs(length - seconds) > 5 { continue }
            let offset = seconds > 0 && length > 0 ? abs(length - seconds) : 0
            fitting.append((song, offset))
        }
        return fitting
    }

    private func makeLyrics(track: Track, lines: [LyricsLine]) -> Lyrics {
        Lyrics(
            trackTitle: track.displayTitle,
            artistName: track.artistName,
            albumName: nil,
            duration: track.duration,
            lines: lines,
            isInstrumental: false,
            language: nil,
            source: LyricsSourceInfo(
                providerID: .netease,
                providerName: "NetEase Cloud Music",
                providerHomepage: LyricsProviderID.netease.homepage,
                creditText: "Lyrics from NetEase Cloud Music"
            ),
            contributors: []
        )
    }
}
