import Foundation

/// Popular artist lookup for search.
///
/// The referenced Spotify mod shows Spotify's monthly listeners because it
/// runs inside Spotify; the IPA itself carries no listener data. Auralis gets
/// the same public numbers instead:
/// - `api.stats.fm` (the public stats.fm API the reference mod also uses)
///   ranks artists by popularity and gives the Spotify artist ID, image and
///   follower count. This makes "alex g" return Alex G first.
/// - `kworb.net/spotify/listeners.html` records the monthly listeners Spotify
///   publishes for the top 2,500 artists (Alex G: 8.8M). The list is fetched
///   at most once a day and cached on disk by Spotify artist ID.
actor ArtistPopularityService {
    static let shared = ArtistPopularityService()

    private let session: URLSession
    private let cacheURL: URL?
    private var listeners: [String: Int]?
    private var listenersDate: Date?

    private static let cacheLifetime: TimeInterval = 86_400

    init(session: URLSession? = nil, cacheURL: URL? = Persistence.monthlyListenersURL()) {
        self.cacheURL = cacheURL
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 12
            configuration.timeoutIntervalForResource = 25
            configuration.waitsForConnectivity = false
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            configuration.urlCache = nil
            configuration.httpCookieStorage = nil
            configuration.httpShouldSetCookies = false
            self.session = URLSession(configuration: configuration)
        }
    }

    // MARK: - Public API

    /// Returns popular artists for the query, most popular first, with monthly
    /// listeners filled in when the public list has the artist.
    func popularArtists(query: String, limit: Int = 6) async -> [Artist] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard trimmed.count >= 2 else { return [] }
        guard let url = searchURL(for: trimmed) else { return [] }
        guard let data = await getJSON(url) else { return [] }
        guard let decoded = try? JSONDecoder().decode(StatsFMSearchResponse.self, from: data) else { return [] }
        let items = decoded.items?.artists ?? []

        await ensureListeners()
        let monthly = listeners ?? [:]

        var result: [Artist] = []
        var seen = Set<String>()
        for item in items {
            guard result.count < limit else { break }
            let name = (item.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { continue }
            let spotifyID = item.externalIds?.spotify?.first(where: { !$0.isEmpty })
            let id: String
            if let spotifyID {
                id = "spotify:\(spotifyID)"
            } else if let numericID = item.id {
                id = "statsfm:\(numericID)"
            } else {
                continue
            }
            let key = LyricsMatch.key(name)
            guard seen.insert(key).inserted else { continue }
            let avatar = item.image.flatMap(URL.init(string:))
            result.append(
                Artist(
                    id: id,
                    name: name,
                    handle: nil,
                    avatarURLs: avatar.map { [$0] } ?? [],
                    bannerURLs: [],
                    bio: nil,
                    followerCount: item.followers,
                    trackCount: nil,
                    permalink: spotifyID.flatMap { URL(string: "https://open.spotify.com/artist/\($0)") },
                    monthlyListeners: spotifyID.flatMap { monthly[$0] },
                    spotifyArtistID: spotifyID
                )
            )
        }
        return result
    }

    // MARK: - stats.fm search

    private struct StatsFMSearchResponse: Decodable {
        let items: Items?

        struct Items: Decodable {
            let artists: [StatsFMArtist]?
        }
    }

    private struct StatsFMArtist: Decodable {
        let id: Int?
        let name: String?
        let followers: Int?
        let spotifyPopularity: Int?
        let image: String?
        let genres: [String]?
        let externalIds: ExternalIds?

        struct ExternalIds: Decodable {
            let spotify: [String]?
        }
    }

    private func searchURL(for query: String) -> URL? {
        var components = URLComponents(string: "https://api.stats.fm/api/v1/search")
        components?.queryItems = [
            URLQueryItem(name: "query", value: query),
            URLQueryItem(name: "type", value: "artists")
        ]
        return components?.url
    }

    // MARK: - Monthly listeners

    private struct ListenersSnapshot: Codable, Sendable {
        let updatedAt: Date
        let listeners: [String: Int]
    }

    private func ensureListeners() async {
        let now = Date()
        if listeners != nil, let date = listenersDate, now.timeIntervalSince(date) < Self.cacheLifetime {
            return
        }
        if let snapshot = loadSnapshot() {
            if listeners == nil {
                listeners = snapshot.listeners
                listenersDate = snapshot.updatedAt
            }
            if now.timeIntervalSince(snapshot.updatedAt) < Self.cacheLifetime, !snapshot.listeners.isEmpty {
                return
            }
        }
        guard let url = URL(string: "https://kworb.net/spotify/listeners.html"),
              let data = await getData(url, userAgent: "Mozilla/5.0 (iPhone; CPU iPhone OS 18_0 like Mac OS X)"),
              let html = String(data: data, encoding: .utf8)
        else { return }
        let parsed = Self.parseKworb(html)
        guard !parsed.isEmpty else { return }
        listeners = parsed
        listenersDate = now
        saveSnapshot(ListenersSnapshot(updatedAt: now, listeners: parsed))
    }

    /// Reads the artist links and their monthly listener counts from kworb's
    /// public "Top Artists by Monthly Listeners" table.
    static func parseKworb(_ html: String) -> [String: Int] {
        let pattern = #"<a href="artist/([A-Za-z0-9]+)_songs\.html">[^<]*</a></div></td><td>([\d,]+)</td>"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else { return [:] }
        let nsHTML = html as NSString
        let matches = regex.matches(in: html, options: [], range: NSRange(location: 0, length: nsHTML.length))
        var counts: [String: Int] = [:]
        counts.reserveCapacity(matches.count)
        for match in matches where match.numberOfRanges >= 3 {
            let id = nsHTML.substring(with: match.range(at: 1))
            let raw = nsHTML.substring(with: match.range(at: 2)).replacingOccurrences(of: ",", with: "")
            if let value = Int(raw), value > 0 {
                counts[id] = value
            }
        }
        return counts
    }

    private func loadSnapshot() -> ListenersSnapshot? {
        guard let cacheURL, let data = try? Data(contentsOf: cacheURL) else { return nil }
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return try? decoder.decode(ListenersSnapshot.self, from: data)
    }

    private func saveSnapshot(_ snapshot: ListenersSnapshot) {
        guard let cacheURL else { return }
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        guard let data = try? encoder.encode(snapshot) else { return }
        try? FileManager.default.createDirectory(
            at: cacheURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: cacheURL, options: [.atomic])
    }

    // MARK: - HTTP

    private func getJSON(_ url: URL) async -> Data? {
        await getData(url, userAgent: "Auralis/1.0 (iOS)")
    }

    private func getData(_ url: URL, userAgent: String) async -> Data? {
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "GET"
        request.setValue(userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json, text/html;q=0.9, */*;q=0.8", forHTTPHeaderField: "Accept")
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse, (200..<300).contains(http.statusCode) else {
                return nil
            }
            return data
        } catch {
            return nil
        }
    }
}
