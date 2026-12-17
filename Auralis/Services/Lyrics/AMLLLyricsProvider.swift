import Foundation

/// AMLL TTML DB (https://github.com/amll-dev/amll-ttml-db) is a community
/// database of TTML lyrics with word timing and background vocals. The API is
/// documented at https://amll.dev/en/reference/http-api/overview and allows
/// third-party clients (50 requests/second per IP). Results link back to the
/// TTML file and list its authors.
struct AMLLLyricsProvider: LyricsProvider {
    let id: LyricsProviderID = .amll
    private let client: LyricsHTTPClient

    init(client: LyricsHTTPClient = .shared) {
        self.client = client
    }

    func lyrics(for track: Track) async throws -> Lyrics {
        let items = try await search(track: track)
        guard let match = pickBest(from: items, track: track) else {
            throw LyricsProviderError.notFound
        }
        let detail = try await fetchDetail(id: match.id)

        guard let ttml = detail.lyrics, !ttml.isEmpty,
              let parsed = TTMLParser.parse(ttml), !parsed.lines.isEmpty
        else {
            throw LyricsProviderError.notFound
        }

        let contributorNames = (detail.authorUsernames ?? []) + (match.authorUsernames ?? []) + parsed.authorLogins
        let contributors = makeContributors(from: contributorNames)

        let album = clean(detail.albumNames?.first) ?? clean(match.albumNames?.first)
        let filename = clean(detail.filename) ?? clean(match.filename)
        let resultURL: URL? = filename.flatMap { name in
            guard let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
                return nil
            }
            return URL(string: "https://github.com/amll-dev/amll-ttml-db/blob/main/raw-lyrics/\(encoded)")
        }

        let source = LyricsSourceInfo(
            providerID: .amll,
            providerName: "AMLL TTML DB",
            providerHomepage: LyricsProviderID.amll.homepage,
            resultURL: resultURL,
            creditText: "Lyrics from AMLL TTML DB"
        )

        return Lyrics(
            trackTitle: track.displayTitle,
            artistName: track.artistName,
            albumName: album,
            duration: track.duration,
            lines: parsed.lines,
            isInstrumental: false,
            language: parsed.language,
            source: source,
            contributors: contributors
        )
    }

    // MARK: - API

    private func search(track: Track) async throws -> [SongItem] {
        var components = URLComponents(string: "https://api.amll.dev/v1/lyrics/search")
        components?.queryItems = [
            URLQueryItem(name: "musicName", value: track.displayTitle),
            URLQueryItem(name: "artistName", value: track.artistName),
            URLQueryItem(name: "pageSize", value: "8")
        ]
        guard let url = components?.url else { throw LyricsProviderError.invalidResponse }
        let response = try await client.get(url)
        let envelope: SearchEnvelope
        do {
            envelope = try JSONDecoder().decode(SearchEnvelope.self, from: response.data)
        } catch {
            throw LyricsProviderError.decoding
        }
        if let status = envelope.status, status != 200 {
            throw LyricsProviderError.unavailable("AMLL status \(status)")
        }
        return envelope.data?.items ?? []
    }

    private func fetchDetail(id: Int64) async throws -> Detail {
        var components = URLComponents(string: "https://api.amll.dev/v1/lyrics/get")
        components?.queryItems = [URLQueryItem(name: "id", value: String(id))]
        guard let url = components?.url else { throw LyricsProviderError.invalidResponse }
        let response = try await client.get(url)
        let envelope: DetailEnvelope
        do {
            envelope = try JSONDecoder().decode(DetailEnvelope.self, from: response.data)
        } catch {
            throw LyricsProviderError.decoding
        }
        if let status = envelope.status, status != 200 {
            throw LyricsProviderError.unavailable("AMLL status \(status)")
        }
        guard let data = envelope.data else { throw LyricsProviderError.notFound }
        return data
    }

    // MARK: - Response models

    private struct SearchEnvelope: Decodable {
        let status: Int?
        let data: SearchData?
    }

    private struct SearchData: Decodable {
        let items: [SongItem]?
    }

    private struct SongItem: Decodable {
        let id: Int64
        let filename: String?
        let musicNames: [String]?
        let artistNames: [String]?
        let albumNames: [String]?
        let authorUsernames: [String]?
    }

    private struct DetailEnvelope: Decodable {
        let status: Int?
        let data: Detail?
    }

    private struct Detail: Decodable {
        let id: Int64?
        let filename: String?
        let musicNames: [String]?
        let artistNames: [String]?
        let albumNames: [String]?
        let authorUsernames: [String]?
        let lyrics: String?
    }

    // MARK: - Matching

    private func pickBest(from items: [SongItem], track: Track) -> SongItem? {
        let targetTitle = normalized(track.displayTitle)
        let targetArtist = normalized(track.artistName)
        guard !targetTitle.isEmpty else { return items.first }

        struct Scored {
            let item: SongItem
            let score: Int
            let index: Int
        }

        var scored: [Scored] = []
        for (index, item) in items.enumerated() {
            let titles = (item.musicNames ?? []).map(normalized)
            let artists = (item.artistNames ?? []).map(normalized)

            let titleScore: Int
            if titles.contains(targetTitle) {
                titleScore = 4
            } else if titles.contains(where: { !$0.isEmpty && ($0.hasPrefix(targetTitle) || targetTitle.hasPrefix($0)) }) {
                titleScore = 3
            } else if titles.contains(where: { title in
                !title.isEmpty && !targetTitle.isEmpty
                    && (title.contains(targetTitle) || targetTitle.contains(title))
            }) {
                titleScore = 2
            } else {
                titleScore = 0
            }
            guard titleScore > 0 else { continue }

            let artistScore: Int
            if !targetArtist.isEmpty, artists.contains(targetArtist) {
                artistScore = 2
            } else if !targetArtist.isEmpty, artists.contains(where: {
                !$0.isEmpty && (targetArtist.contains($0) || $0.contains(targetArtist))
            }) {
                artistScore = 1
            } else {
                artistScore = 0
            }
            scored.append(Scored(item: item, score: titleScore + artistScore, index: index))
        }

        let ordered = scored.sorted { lhs, rhs in
            if lhs.score != rhs.score { return lhs.score > rhs.score }
            return lhs.index < rhs.index
        }
        return ordered.first?.item
    }

    private func normalized(_ value: String) -> String {
        value
            .folding(options: [.caseInsensitive, .diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
            .split(whereSeparator: { !$0.isLetter && !$0.isNumber })
            .joined(separator: " ")
    }

    // MARK: - Helpers

    private func makeContributors(from rawNames: [String]) -> [LyricsContributor] {
        var seen = Set<String>()
        var result: [LyricsContributor] = []
        for raw in rawNames {
            var name = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            if name.hasPrefix("@") { name.removeFirst() }
            guard !name.isEmpty else { continue }
            let key = name.lowercased()
            guard !seen.contains(key) else { continue }
            seen.insert(key)
            let encoded = name.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? name
            let url = URL(string: "https://github.com/\(encoded)")
            result.append(
                LyricsContributor(name: name, role: "AMLL lyric author", url: url)
            )
        }
        return result
    }

    private func clean(_ value: String?) -> String? {
        guard let value else { return nil }
        let trimmed = value.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? nil : trimmed
    }
}
