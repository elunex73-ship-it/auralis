import Foundation

/// QQ Music: line-timed LRC lyrics for Mandarin, Cantonese and other Asian
/// songs. Ported from the reference Spotify mod's QQ Music source. The search
/// is matched on title, singer and length (within 6 seconds) and falls back
/// to a simpler query when the first one finds no match. The lyric answer is
/// base64-encoded LRC.
struct QQMusicLyricsProvider: LyricsProvider {
    let id: LyricsProviderID = .qqmusic
    private let client: LyricsHTTPClient

    init(client: LyricsHTTPClient = .shared) {
        self.client = client
    }

    private struct SearchResponse: Decodable {
        let data: SearchData?
    }

    private struct SearchData: Decodable {
        let song: SongPage?
    }

    private struct SongPage: Decodable {
        let list: [Song]?
    }

    private struct Song: Decodable {
        let id: Int?
        let mid: String?
        let name: String?
        let title: String?
        let interval: Int?
        let singer: [Singer]?
    }

    private struct Singer: Decodable {
        let name: String?
    }

    private struct LyricResponse: Decodable {
        let req: LyricData?
    }

    private struct LyricData: Decodable {
        let data: LyricPayload?
    }

    private struct LyricPayload: Decodable {
        let lyric: String?
    }

    func lyrics(for track: Track) async throws -> Lyrics {
        let title = track.displayTitle
        let lead = LyricsMatch.leadArtist(track.artistName)
        let seconds = track.duration.isFinite ? Int(track.duration.rounded()) : 0
        let titleKey = LyricsMatch.key(title)
        guard !titleKey.isEmpty, !LyricsMatch.key(lead).isEmpty else {
            throw LyricsProviderError.notFound
        }

        let headers = ["Referer": "https://y.qq.com/"]
        let core = LyricsMatch.coreTitle(title)
        var queries = ["\(title) \(lead)"]
        if core.caseInsensitiveCompare(title) != .orderedSame, !core.isEmpty {
            queries.append("\(core) \(lead)")
        }
        queries.append(title)

        var chosen: Song?
        var lastError: LyricsProviderError?
        for query in queries {
            do {
                let songs = try await searchSongs(query: query, headers: headers)
                chosen = Self.chosenSong(in: songs, track: track, seconds: seconds)
                if chosen != nil { break }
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
        if chosen == nil, let lastError { throw lastError }
        guard let song = chosen else { throw LyricsProviderError.notFound }

        var songID: Any = song.mid ?? ""
        if let numericID = song.id {
            songID = numericID
        }
        let body: [String: Any] = [
            "comm": ["ct": "19", "cv": "1859", "uin": "0"],
            "req": [
                "module": "music.musichallSong.PlayLyricInfo",
                "method": "GetPlayLyricInfo",
                "param": [
                    "crypt": 0,
                    "qrc": 0,
                    "songID": songID
                ]
            ]
        ]
        guard let requestURL = URL(string: "https://u.y.qq.com/cgi-bin/musicu.fcg"),
              JSONSerialization.isValidJSONObject(body),
              let bodyData = try? JSONSerialization.data(withJSONObject: body)
        else {
            throw LyricsProviderError.invalidResponse
        }

        let lyricResponse = try await client.postJSON(requestURL, body: bodyData, headers: headers)
        guard let lyric = try? JSONDecoder().decode(LyricResponse.self, from: lyricResponse.data),
              let encoded = lyric.req?.data?.lyric,
              !encoded.isEmpty
        else {
            throw LyricsProviderError.notFound
        }

        let lrcData = Data(base64Encoded: encoded, options: .ignoreUnknownCharacters)
        guard let lrcData, let lrc = String(data: lrcData, encoding: .utf8) else {
            throw LyricsProviderError.notFound
        }
        let lines = LRCParser.parse(lrc, duration: track.duration)
        if lines.isEmpty {
            let plain = Lyrics.plainLines(from: lrc)
            guard !plain.isEmpty else { throw LyricsProviderError.notFound }
            return makeLyrics(track: track, lines: plain)
        }

        return makeLyrics(track: track, lines: lines)
    }

    private func searchSongs(query: String, headers: [String: String]) async throws -> [Song] {
        var components = URLComponents(string: "https://c.y.qq.com/soso/fcgi-bin/client_search_cp")
        components?.queryItems = [
            URLQueryItem(name: "format", value: "json"),
            URLQueryItem(name: "w", value: query),
            URLQueryItem(name: "n", value: "10"),
            URLQueryItem(name: "p", value: "1"),
            URLQueryItem(name: "cr", value: "1"),
            URLQueryItem(name: "new_json", value: "1")
        ]
        guard let searchURL = components?.url else { throw LyricsProviderError.invalidResponse }

        let searchResponse = try await client.get(searchURL, headers: headers)
        do {
            let decoded = try JSONDecoder().decode(SearchResponse.self, from: searchResponse.data)
            return decoded.data?.song?.list ?? []
        } catch {
            throw LyricsProviderError.decoding
        }
    }

    /// Closest song whose title, singer and length agree with the track.
    private static func chosenSong(in songs: [Song], track: Track, seconds: Int) -> Song? {
        var best: (song: Song, offset: Int)?
        for song in songs {
            let candidateName = song.name ?? song.title ?? ""
            guard LyricsMatch.sameTitle(candidateName, track.displayTitle) else { continue }
            let singers = (song.singer ?? []).compactMap(\.name)
            guard singers.contains(where: { LyricsMatch.sameArtist($0, track.artistName) }) else { continue }
            let length = song.interval ?? 0
            if seconds > 0, length > 0, abs(length - seconds) > 6 { continue }
            guard song.id != nil || !(song.mid ?? "").isEmpty else { continue }
            let offset = seconds > 0 && length > 0 ? abs(length - seconds) : 0
            if best == nil || offset < (best?.offset ?? Int.max) {
                best = (song, offset)
            }
        }
        return best?.song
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
                providerID: .qqmusic,
                providerName: "QQ Music",
                providerHomepage: LyricsProviderID.qqmusic.homepage,
                creditText: "Lyrics from QQ Music"
            ),
            contributors: []
        )
    }
}
