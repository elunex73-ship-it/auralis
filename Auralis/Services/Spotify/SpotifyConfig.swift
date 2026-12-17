import CryptoKit
import Foundation

/// Fixed settings for "Import from Spotify". Spotify's Web API uses OAuth 2.0
/// with PKCE for public clients, so no client secret is stored on the phone.
enum SpotifyImportConfig {
    static let callbackScheme = "auralis"
    static let redirectURI = "auralis://spotify-callback"
    static let authorizeEndpoint = "https://accounts.spotify.com/authorize"
    static let tokenEndpoint = "https://accounts.spotify.com/api/token"
    static let apiBase = "https://api.spotify.com/v1"
    static let scopes = [
        "playlist-read-private",
        "playlist-read-collaborative",
        "user-library-read",
        "user-follow-read"
    ]

    static func authorizeURL(clientID: String, pkce: SpotifyPKCE) -> URL? {
        var components = URLComponents(string: authorizeEndpoint)
        components?.queryItems = [
            URLQueryItem(name: "client_id", value: clientID),
            URLQueryItem(name: "response_type", value: "code"),
            URLQueryItem(name: "redirect_uri", value: redirectURI),
            URLQueryItem(name: "code_challenge_method", value: "S256"),
            URLQueryItem(name: "code_challenge", value: pkce.challenge),
            URLQueryItem(name: "state", value: pkce.state),
            URLQueryItem(name: "scope", value: scopes.joined(separator: " "))
        ]
        return components?.url
    }
}

/// One PKCE verifier, challenge and state for a single sign-in attempt.
struct SpotifyPKCE: Sendable {
    let verifier: String
    let challenge: String
    let state: String

    init() {
        let verifier = SpotifyPKCE.randomURLSafe(byteCount: 64)
        self.verifier = verifier
        self.state = SpotifyPKCE.randomURLSafe(byteCount: 16)
        let digest = SHA256.hash(data: Data(verifier.utf8))
        self.challenge = Data(digest).base64URLEncodedString()
    }

    private static func randomURLSafe(byteCount: Int) -> String {
        var generator = SystemRandomNumberGenerator()
        let bytes = (0..<byteCount).map { _ in UInt8.random(in: 0...255, using: &generator) }
        return Data(bytes).base64URLEncodedString()
    }
}

private extension Data {
    func base64URLEncodedString() -> String {
        base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }
}

enum SpotifyImportError: LocalizedError, Sendable {
    case missingClientID
    case cancelled
    case invalidCallback
    case denied(String)
    case notSignedIn
    case api(status: Int, message: String?)
    case invalidResponse
    case network

    var errorDescription: String? {
        switch self {
        case .missingClientID:
            return "Add your Spotify Client ID first."
        case .cancelled:
            return "Sign-in was cancelled."
        case .invalidCallback:
            return "Spotify sent an unexpected reply. Try again."
        case .denied(let reason):
            if reason == "access_denied" {
                return "Spotify access was not granted."
            }
            return "Spotify error: \(reason)"
        case .notSignedIn:
            return "Sign in with Spotify first."
        case .api(let status, let message):
            if let message, !message.isEmpty {
                return "Spotify: \(message)"
            }
            return "Spotify returned an error (\(status))."
        case .invalidResponse:
            return "Spotify sent an answer Auralis could not read."
        case .network:
            return "Could not reach Spotify. Check your connection and try again."
        }
    }
}
