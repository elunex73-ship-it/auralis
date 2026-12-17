import Foundation

struct LyricsHTTPResponse: Sendable {
    let data: Data
    let statusCode: Int
    let retryAfter: TimeInterval?
}

/// Small, isolated HTTP client for lyric services. It sends no cookies, uses
/// no credentials, identifies the app with a User-Agent, and sends only the
/// query parameters each provider builds from a track.
actor LyricsHTTPClient {
    static let shared = LyricsHTTPClient()

    /// Replace the URL with your project page or a contact address before
    /// shipping. LRCLIB and lrcmux ask clients to identify themselves.
    static let userAgent = "Auralis/1.0 (iOS lyrics; contact: auralis@example.com)"

    private let session: URLSession

    init(session: URLSession? = nil) {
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
            configuration.httpAdditionalHeaders = [
                "Accept": "application/json",
                "User-Agent": Self.userAgent
            ]
            self.session = URLSession(configuration: configuration)
        }
    }

    func get(
        _ url: URL,
        accept: String = "application/json",
        headers: [String: String] = [:]
    ) async throws -> LyricsHTTPResponse {
        var request = URLRequest(url: url, timeoutInterval: 12)
        request.httpMethod = "GET"
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue(accept, forHTTPHeaderField: "Accept")
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
        return try await perform(request)
    }

    /// Fetches text (TTML, LRC and similar) from a provider's result URL.
    func getText(
        _ url: URL,
        accept: String = "text/plain, application/xml, text/xml, */*",
        headers: [String: String] = [:]
    ) async throws -> String {
        let response = try await get(url, accept: accept, headers: headers)
        let text = String(data: response.data, encoding: .utf8)
            ?? String(decoding: response.data, as: UTF8.self)
        guard !text.isEmpty else { throw LyricsProviderError.decoding }
        return text
    }

    /// Sends a small JSON body (for example QQ Music's lyric request).
    func postJSON(
        _ url: URL,
        body: Data,
        headers: [String: String] = [:]
    ) async throws -> LyricsHTTPResponse {
        var request = URLRequest(url: url, timeoutInterval: 12)
        request.httpMethod = "POST"
        request.setValue(Self.userAgent, forHTTPHeaderField: "User-Agent")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = body
        for (name, value) in headers {
            request.setValue(value, forHTTPHeaderField: name)
        }
        return try await perform(request)
    }

    private func perform(_ request: URLRequest) async throws -> LyricsHTTPResponse {
        do {
            let (data, response) = try await session.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                throw LyricsProviderError.invalidResponse
            }

            let retryAfter = Self.retryAfter(from: http)
            switch http.statusCode {
            case 200..<300:
                return LyricsHTTPResponse(data: data, statusCode: http.statusCode, retryAfter: nil)
            case 404:
                throw LyricsProviderError.notFound
            case 429, 503:
                throw LyricsProviderError.rateLimited(retryAfter: retryAfter)
            default:
                throw LyricsProviderError.http(status: http.statusCode)
            }
        } catch let error as LyricsProviderError {
            throw error
        } catch is CancellationError {
            throw CancellationError()
        } catch let error as URLError {
            if error.code == .cancelled {
                throw CancellationError()
            }
            switch error.code {
            case .notConnectedToInternet, .dataNotAllowed, .internationalRoamingOff:
                throw LyricsProviderError.offline
            default:
                throw LyricsProviderError.network
            }
        } catch {
            throw LyricsProviderError.network
        }
    }

    private static func retryAfter(from response: HTTPURLResponse) -> TimeInterval? {
        guard let raw = response.value(forHTTPHeaderField: "Retry-After")?
            .trimmingCharacters(in: .whitespacesAndNewlines),
            !raw.isEmpty
        else { return nil }

        if let seconds = TimeInterval(raw) {
            return max(0, seconds)
        }

        let formatter = DateFormatter()
        formatter.locale = Locale(identifier: "en_US_POSIX")
        formatter.timeZone = TimeZone(secondsFromGMT: 0)
        formatter.dateFormat = "EEE',' dd MMM yyyy HH':'mm':'ss z"
        if let date = formatter.date(from: raw) {
            return max(0, date.timeIntervalSinceNow)
        }
        return nil
    }
}
