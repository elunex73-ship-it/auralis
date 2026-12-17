import Foundation

struct SpotifyTokens: Sendable {
    let accessToken: String
    let refreshToken: String?
    let expiresAt: Date
}

struct SpotifyProfile: Sendable, Hashable {
    let id: String
    let displayName: String
}

struct SpotifyPlaylistSummary: Identifiable, Sendable, Hashable {
    let id: String
    let name: String
    let ownerName: String
    let trackCount: Int
    let imageURL: URL?
}

struct SpotifySong: Sendable, Hashable {
    let id: String
    let title: String
    let artists: [String]
    let duration: TimeInterval
    let albumName: String?

    /// Query sent to the Audius search endpoint (no Spotify data leaves the API).
    var searchQuery: String {
        let lead = artists.first?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return lead.isEmpty ? title : "\(title) \(lead)"
    }
}

struct SpotifyArtistSummary: Identifiable, Sendable, Hashable {
    let id: String
    let name: String
}

/// Token endpoint calls for the OAuth 2.0 PKCE flow. No client secret is used.
enum SpotifyAuthAPI {
    private static let session: URLSession = {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 15
        configuration.timeoutIntervalForResource = 30
        configuration.waitsForConnectivity = false
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.urlCache = nil
        configuration.httpCookieStorage = nil
        configuration.httpShouldSetCookies = false
        return URLSession(configuration: configuration)
    }()

    static func exchangeCode(clientID: String, code: String, verifier: String) async throws -> SpotifyTokens {
        try await tokenRequest(fields: [
            "grant_type": "authorization_code",
            "code": code,
            "redirect_uri": SpotifyImportConfig.redirectURI,
            "client_id": clientID,
            "code_verifier": verifier
        ])
    }

    static func refresh(clientID: String, refreshToken: String) async throws -> SpotifyTokens {
        try await tokenRequest(fields: [
            "grant_type": "refresh_token",
            "refresh_token": refreshToken,
            "client_id": clientID
        ])
    }

    private struct TokenResponse: Decodable {
        let access_token: String?
        let refresh_token: String?
        let expires_in: Double?
    }

    private struct OAuthErrorBody: Decodable {
        let error: String?
        let error_description: String?
    }

    private static func tokenRequest(fields: [String: String]) async throws -> SpotifyTokens {
        guard let url = URL(string: SpotifyImportConfig.tokenEndpoint) else {
            throw SpotifyImportError.invalidResponse
        }
        var components = URLComponents()
        components.queryItems = fields.map { URLQueryItem(name: $0.key, value: $0.value) }
        let body = components.percentEncodedQuery ?? ""

        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "POST"
        request.setValue("application/x-www-form-urlencoded", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.httpBody = Data(body.utf8)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError {
            if error.code == .cancelled { throw CancellationError() }
            throw SpotifyImportError.network
        } catch {
            throw SpotifyImportError.network
        }
        guard let http = response as? HTTPURLResponse else {
            throw SpotifyImportError.invalidResponse
        }

        guard (200..<300).contains(http.statusCode) else {
            let decoded = try? JSONDecoder().decode(OAuthErrorBody.self, from: data)
            let detail = decoded?.error_description ?? decoded?.error
            if http.statusCode == 400, decoded?.error == "invalid_grant" {
                throw SpotifyImportError.denied(detail ?? "The sign-in expired. Try again.")
            }
            throw SpotifyImportError.api(status: http.statusCode, message: detail)
        }

        guard let decoded = try? JSONDecoder().decode(TokenResponse.self, from: data),
              let accessToken = decoded.access_token, !accessToken.isEmpty
        else {
            throw SpotifyImportError.invalidResponse
        }
        let lifetime = decoded.expires_in ?? 3600
        return SpotifyTokens(
            accessToken: accessToken,
            refreshToken: decoded.refresh_token,
            expiresAt: Date().addingTimeInterval(lifetime)
        )
    }
}

/// Minimal Spotify Web API client used by the import screen. It reads the
/// signed-in listener's playlists, liked songs and followed artists, then
/// matches the songs against the Audius catalog. Spotify audio is never played.
actor SpotifyClient {
    private let clientID: String
    private var tokens: SpotifyTokens
    private let session: URLSession

    init(clientID: String, tokens: SpotifyTokens, session: URLSession? = nil) {
        self.clientID = clientID
        self.tokens = tokens
        if let session {
            self.session = session
        } else {
            let configuration = URLSessionConfiguration.ephemeral
            configuration.timeoutIntervalForRequest = 15
            configuration.timeoutIntervalForResource = 30
            configuration.waitsForConnectivity = false
            configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
            configuration.urlCache = nil
            configuration.httpCookieStorage = nil
            configuration.httpShouldSetCookies = false
            self.session = URLSession(configuration: configuration)
        }
    }

    static func authorized(clientID: String, code: String, verifier: String) async throws -> SpotifyClient {
        let tokens = try await SpotifyAuthAPI.exchangeCode(clientID: clientID, code: code, verifier: verifier)
        return SpotifyClient(clientID: clientID, tokens: tokens)
    }

    // MARK: - Public reads

    func profile() async throws -> SpotifyProfile {
        guard let url = URL(string: "\(SpotifyImportConfig.apiBase)/me") else {
            throw SpotifyImportError.invalidResponse
        }
        let dto: ProfileDTO = try await get(url, as: ProfileDTO.self)
        guard let id = dto.id, !id.isEmpty else { throw SpotifyImportError.invalidResponse }
        let trimmed = dto.display_name?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        return SpotifyProfile(id: id, displayName: trimmed.isEmpty ? "Spotify account" : trimmed)
    }

    func playlists() async throws -> [SpotifyPlaylistSummary] {
        guard let start = URL(string: "\(SpotifyImportConfig.apiBase)/me/playlists?limit=50") else {
            throw SpotifyImportError.invalidResponse
        }
        let pageItems: [PlaylistDTO] = try await collect(
            start: start,
            page: { (page: PlaylistsPage) in page.items },
            next: { (page: PlaylistsPage) in page.next }
        )
        return pageItems.compactMap { dto in
            guard let id = dto.id, !id.isEmpty else { return nil }
            let name = (dto.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let owner = dto.owner?.display_name ?? dto.owner?.id ?? "Spotify"
            let count = dto.items?.total ?? dto.tracks?.total ?? 0
            let imageURL = dto.images?.compactMap(\.url).first.flatMap(URL.init(string:))
            return SpotifyPlaylistSummary(
                id: id,
                name: name.isEmpty ? "Untitled playlist" : name,
                ownerName: owner,
                trackCount: max(count, 0),
                imageURL: imageURL
            )
        }
    }

    func playlistSongs(id: String) async throws -> [SpotifySong] {
        let encoded = id.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) ?? id
        guard let itemsURL = URL(string: "\(SpotifyImportConfig.apiBase)/playlists/\(encoded)/items?limit=100") else {
            throw SpotifyImportError.invalidResponse
        }
        let entries: [PlaylistEntryDTO]
        do {
            entries = try await collectEntries(start: itemsURL)
        } catch SpotifyImportError.api(let status, _) where status == 404 {
            // Older Spotify apps still expose the previous /tracks path.
            guard let tracksURL = URL(string: "\(SpotifyImportConfig.apiBase)/playlists/\(encoded)/tracks?limit=100") else {
                throw SpotifyImportError.invalidResponse
            }
            entries = try await collectEntries(start: tracksURL)
        }
        return songs(from: entries)
    }

    func likedSongs() async throws -> [SpotifySong] {
        guard let start = URL(string: "\(SpotifyImportConfig.apiBase)/me/tracks?limit=50") else {
            throw SpotifyImportError.invalidResponse
        }
        let entries = try await collectEntries(start: start)
        return songs(from: entries)
    }

    func followedArtists() async throws -> [SpotifyArtistSummary] {
        guard let start = URL(string: "\(SpotifyImportConfig.apiBase)/me/following?type=artist&limit=50") else {
            throw SpotifyImportError.invalidResponse
        }
        let items: [FollowedArtistDTO] = try await collect(
            start: start,
            page: { (page: FollowedPage) in page.artists?.items },
            next: { (page: FollowedPage) in page.artists?.next }
        )
        return items.compactMap { dto in
            guard let id = dto.id, !id.isEmpty else { return nil }
            let name = (dto.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !name.isEmpty else { return nil }
            return SpotifyArtistSummary(id: id, name: name)
        }
    }

    // MARK: - Helpers

    private func collectEntries(start: URL) async throws -> [PlaylistEntryDTO] {
        try await collect(
            start: start,
            page: { (page: PlaylistEntriesPage) in page.items },
            next: { (page: PlaylistEntriesPage) in page.next }
        )
    }

    private func songs(from entries: [PlaylistEntryDTO]) -> [SpotifySong] {
        var songs: [SpotifySong] = []
        var seen = Set<String>()
        for entry in entries {
            guard let object = entry.item ?? entry.track,
                  let id = object.id, !id.isEmpty,
                  object.is_local != true
            else { continue }
            let title = (object.name ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let artists = (object.artists ?? []).compactMap(\.name).map {
                $0.trimmingCharacters(in: .whitespacesAndNewlines)
            }.filter { !$0.isEmpty }
            guard !title.isEmpty, !artists.isEmpty, seen.insert(id).inserted else { continue }
            let durationMS = object.duration_ms ?? 0
            songs.append(
                SpotifySong(
                    id: id,
                    title: title,
                    artists: artists,
                    duration: durationMS > 0 ? Double(durationMS) / 1000 : 0,
                    albumName: object.album?.name
                )
            )
        }
        return songs
    }

    private func collect<Page: Decodable, Element>(
        start: URL,
        page: (Page) -> [Element]?,
        next: (Page) -> String?
    ) async throws -> [Element] {
        var results: [Element] = []
        var current: URL? = start
        var pageCount = 0
        while let url = current, pageCount < 100 {
            let value: Page = try await get(url, as: Page.self)
            if let elements = page(value) {
                results.append(contentsOf: elements)
            }
            pageCount += 1
            if let nextString = next(value), let nextURL = URL(string: nextString) {
                current = nextURL
            } else {
                current = nil
            }
        }
        return results
    }

    private func validAccessToken() async throws -> String {
        if tokens.expiresAt.timeIntervalSinceNow > 60 {
            return tokens.accessToken
        }
        try await refreshAccessToken()
        return tokens.accessToken
    }

    private func refreshAccessToken() async throws {
        guard let refresh = tokens.refreshToken, !refresh.isEmpty else {
            throw SpotifyImportError.notSignedIn
        }
        let fresh = try await SpotifyAuthAPI.refresh(clientID: clientID, refreshToken: refresh)
        tokens = SpotifyTokens(
            accessToken: fresh.accessToken,
            refreshToken: fresh.refreshToken ?? refresh,
            expiresAt: fresh.expiresAt
        )
    }

    private func get<T: Decodable>(_ url: URL, as type: T.Type, canRetry: Bool = true) async throws -> T {
        let token = try await validAccessToken()
        var request = URLRequest(url: url, timeoutInterval: 15)
        request.httpMethod = "GET"
        request.setValue("Bearer \(token)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError {
            if error.code == .cancelled { throw CancellationError() }
            throw SpotifyImportError.network
        } catch {
            throw SpotifyImportError.network
        }
        guard let http = response as? HTTPURLResponse else {
            throw SpotifyImportError.invalidResponse
        }

        switch http.statusCode {
        case 200..<300:
            do {
                return try JSONDecoder().decode(T.self, from: data)
            } catch {
                throw SpotifyImportError.invalidResponse
            }
        case 401:
            if canRetry {
                try await refreshAccessToken()
                return try await get(url, as: T.self, canRetry: false)
            }
            throw SpotifyImportError.api(status: 401, message: "Please sign in with Spotify again.")
        case 403:
            throw SpotifyImportError.api(
                status: 403,
                message: Self.apiMessage(from: data)
                    ?? "Spotify did not allow this request. Check the app settings in the Spotify developer dashboard."
            )
        case 429:
            throw SpotifyImportError.api(status: 429, message: "Spotify is busy. Wait a minute and try again.")
        default:
            throw SpotifyImportError.api(status: http.statusCode, message: Self.apiMessage(from: data))
        }
    }

    private static func apiMessage(from data: Data) -> String? {
        struct Envelope: Decodable {
            struct Inner: Decodable { let message: String? }
            let error: Inner?
        }
        guard let decoded = try? JSONDecoder().decode(Envelope.self, from: data),
              let message = decoded.error?.message?.trimmingCharacters(in: .whitespacesAndNewlines),
              !message.isEmpty
        else { return nil }
        return message
    }
}

// MARK: - DTOs

private struct ProfileDTO: Decodable {
    let id: String?
    let display_name: String?
}

private struct ImageDTO: Decodable {
    let url: String?
}

private struct CountDTO: Decodable {
    let total: Int?
}

private struct OwnerDTO: Decodable {
    let display_name: String?
    let id: String?
}

private struct PlaylistsPage: Decodable {
    let items: [PlaylistDTO]?
    let next: String?
}

private struct PlaylistDTO: Decodable {
    let id: String?
    let name: String?
    let owner: OwnerDTO?
    let tracks: CountDTO?
    let items: CountDTO?
    let images: [ImageDTO]?
}

private struct PlaylistEntriesPage: Decodable {
    let items: [PlaylistEntryDTO]?
    let next: String?
}

/// Spotify renamed the object inside playlist and liked-song entries from
/// `track` to `item` in the 2026 API; both are accepted.
private struct PlaylistEntryDTO: Decodable {
    let track: TrackObjectDTO?
    let item: TrackObjectDTO?
}

private struct TrackObjectDTO: Decodable {
    let id: String?
    let name: String?
    let artists: [ArtistRefDTO]?
    let duration_ms: Int?
    let is_local: Bool?
    let album: AlbumRefDTO?
}

private struct ArtistRefDTO: Decodable {
    let name: String?
}

private struct AlbumRefDTO: Decodable {
    let name: String?
}

private struct FollowedPage: Decodable {
    let artists: FollowedArtistsDTO?
}

private struct FollowedArtistsDTO: Decodable {
    let items: [FollowedArtistDTO]?
    let next: String?
}

private struct FollowedArtistDTO: Decodable {
    let id: String?
    let name: String?
}
