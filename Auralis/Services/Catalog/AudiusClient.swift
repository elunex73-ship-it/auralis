import Foundation

enum TrendingWindow: String, Sendable {
    case week
    case month
    case allTime
}

/// Async client for the public Audius API. No API key, account, or
/// third-party SDK is needed. Responses are cached on disk for offline use.
actor AudiusClient {
    static let shared = AudiusClient()

    private let session: URLSession
    private let cache: ResponseCache
    private let decoder = JSONDecoder()
    private let baseURLString = "https://api.audius.co/v1"
    private let appName = "Auralis"

    init(session: URLSession? = nil, cache: ResponseCache = .shared) {
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 8
            configuration.timeoutIntervalForResource = 20
            configuration.waitsForConnectivity = false
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            configuration.urlCache = nil
            configuration.httpAdditionalHeaders = [
                "Accept": "application/json",
                "User-Agent": "Auralis/1.0 (iOS)"
            ]
            self.session = URLSession(configuration: configuration)
        }
        self.cache = cache
    }

    // MARK: - Tracks

    func trendingTracks(
        time: TrendingWindow = .week,
        genre: String? = nil,
        limit: Int = 20
    ) async throws -> CatalogPayload<[Track]> {
        var query = ["time": time.rawValue, "limit": String(clampedLimit(limit))]
        if let genre, !genre.isEmpty { query["genre"] = genre }

        let response = try await perform(
            path: "/tracks/trending",
            query: query,
            as: AudiusListResponse<AudiusTrackDTO>.self
        )
        return CatalogPayload(
            value: response.value.data.compactMap(AudiusMapper.mapTrack),
            isFromCache: response.isFromCache
        )
    }

    func searchTracks(query: String, limit: Int = 20) async throws -> CatalogPayload<[Track]> {
        let response = try await perform(
            path: "/tracks/search",
            query: ["query": query, "limit": String(clampedLimit(limit))],
            as: AudiusListResponse<AudiusTrackDTO>.self
        )
        return CatalogPayload(
            value: response.value.data.compactMap(AudiusMapper.mapTrack),
            isFromCache: response.isFromCache
        )
    }

    // MARK: - Artists

    func searchArtists(query: String, limit: Int = 12) async throws -> CatalogPayload<[Artist]> {
        let response = try await perform(
            path: "/users/search",
            query: ["query": query, "limit": String(clampedLimit(limit))],
            as: AudiusListResponse<AudiusUserDTO>.self
        )
        return CatalogPayload(
            value: response.value.data.compactMap(AudiusMapper.mapArtist),
            isFromCache: response.isFromCache
        )
    }

    func artist(id: String) async throws -> CatalogPayload<Artist> {
        let response = try await perform(
            path: "/users/\(encoded(id))",
            as: AudiusItemResponse<AudiusUserDTO>.self
        )
        guard let artist = AudiusMapper.mapArtist(response.value.data) else {
            throw CatalogError.notFound
        }
        return CatalogPayload(value: artist, isFromCache: response.isFromCache)
    }

    func artistTracks(id: String, limit: Int = 25) async throws -> CatalogPayload<[Track]> {
        let response = try await perform(
            path: "/users/\(encoded(id))/tracks",
            query: ["limit": String(clampedLimit(limit))],
            as: AudiusListResponse<AudiusTrackDTO>.self
        )
        return CatalogPayload(
            value: response.value.data.compactMap(AudiusMapper.mapTrack),
            isFromCache: response.isFromCache
        )
    }

    func artistAlbums(id: String, limit: Int = 12) async throws -> CatalogPayload<[CatalogPlaylist]> {
        let response = try await perform(
            path: "/users/\(encoded(id))/albums",
            query: ["limit": String(clampedLimit(limit))],
            as: AudiusListResponse<AudiusPlaylistDTO>.self
        )
        return CatalogPayload(
            value: response.value.data.compactMap(AudiusMapper.mapPlaylist),
            isFromCache: response.isFromCache
        )
    }

    // MARK: - Playlists and albums

    func trendingPlaylists(time: TrendingWindow = .week, limit: Int = 12) async throws -> CatalogPayload<[CatalogPlaylist]> {
        let response = try await perform(
            path: "/playlists/trending",
            query: ["time": time.rawValue, "limit": String(clampedLimit(limit))],
            as: AudiusListResponse<AudiusPlaylistDTO>.self
        )
        return CatalogPayload(
            value: response.value.data.compactMap(AudiusMapper.mapPlaylist),
            isFromCache: response.isFromCache
        )
    }

    func searchPlaylists(query: String, limit: Int = 12) async throws -> CatalogPayload<[CatalogPlaylist]> {
        let response = try await perform(
            path: "/playlists/search",
            query: ["query": query, "limit": String(clampedLimit(limit))],
            as: AudiusListResponse<AudiusPlaylistDTO>.self
        )
        return CatalogPayload(
            value: response.value.data.compactMap(AudiusMapper.mapPlaylist),
            isFromCache: response.isFromCache
        )
    }

    func playlist(id: String) async throws -> CatalogPayload<CatalogPlaylist> {
        // Audius v1 answers /playlists/{id} with a one-element data array.
        let response = try await perform(
            path: "/playlists/\(encoded(id))",
            as: AudiusListResponse<AudiusPlaylistDTO>.self
        )
        guard let playlist = response.value.data.compactMap(AudiusMapper.mapPlaylist).first else {
            throw CatalogError.notFound
        }
        return CatalogPayload(value: playlist, isFromCache: response.isFromCache)
    }

    func playlistTracks(id: String, limit: Int = 100) async throws -> CatalogPayload<[Track]> {
        let response = try await perform(
            path: "/playlists/\(encoded(id))/tracks",
            query: ["limit": String(clampedLimit(limit))],
            as: AudiusListResponse<AudiusTrackDTO>.self
        )
        return CatalogPayload(
            value: response.value.data.compactMap(AudiusMapper.mapTrack),
            isFromCache: response.isFromCache
        )
    }

    // MARK: - Networking

    private func perform<Response: Decodable & Sendable>(
        path: String,
        query: [String: String] = [:],
        as type: Response.Type
    ) async throws -> CatalogPayload<Response> {
        let url = try makeURL(path: path, query: query)
        var request = URLRequest(url: url, timeoutInterval: 8)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw CatalogError.server
            }

            guard (200..<300).contains(http.statusCode) else {
                if let cached = await cache.data(for: url),
                   let value = try? decoder.decode(Response.self, from: cached) {
                    return CatalogPayload(value: value, isFromCache: true)
                }
                throw CatalogError.from(statusCode: http.statusCode)
            }

            do {
                let value = try decoder.decode(Response.self, from: data)
                await cache.store(data, for: url)
                return CatalogPayload(value: value, isFromCache: false)
            } catch {
                if let cached = await cache.data(for: url),
                   let value = try? decoder.decode(Response.self, from: cached) {
                    return CatalogPayload(value: value, isFromCache: true)
                }
                throw CatalogError.decoding
            }
        } catch let error as CatalogError {
            throw error
        } catch {
            if let cached = await cache.data(for: url),
               let value = try? decoder.decode(Response.self, from: cached) {
                return CatalogPayload(value: value, isFromCache: true)
            }
            throw CatalogError.from(error)
        }
    }

    private func makeURL(path: String, query: [String: String] = [:]) throws -> URL {
        guard var components = URLComponents(string: baseURLString) else {
            throw CatalogError.invalidURL
        }
        components.path += path
        var items = query
            .sorted { $0.key < $1.key }
            .map { URLQueryItem(name: $0.key, value: $0.value) }
        items.append(URLQueryItem(name: "app_name", value: appName))
        components.queryItems = items
        guard let url = components.url else { throw CatalogError.invalidURL }
        return url
    }

    private func encoded(_ segment: String) -> String {
        segment.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? segment
    }

    private func clampedLimit(_ value: Int) -> Int {
        min(max(value, 1), 100)
    }
}
