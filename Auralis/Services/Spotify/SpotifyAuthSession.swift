import AuthenticationServices
import UIKit

/// Result of a successful Spotify sign-in: the authorization code and the PKCE
/// verifier needed to exchange it for tokens.
struct SpotifyAuthCode: Sendable {
    let code: String
    let verifier: String
}

/// Opens Spotify's sign-in page in `ASWebAuthenticationSession` and waits for
/// the `auralis://spotify-callback` redirect.
@MainActor
final class SpotifyAuthSession: NSObject, ASWebAuthenticationPresentationContextProviding {
    private var session: ASWebAuthenticationSession?

    func requestCode(clientID: String) async throws -> SpotifyAuthCode {
        let pkce = SpotifyPKCE()
        guard let url = SpotifyImportConfig.authorizeURL(clientID: clientID, pkce: pkce) else {
            throw SpotifyImportError.missingClientID
        }

        return try await withCheckedThrowingContinuation { continuation in
            let gate = AuthCodeGate(continuation)
            let session = ASWebAuthenticationSession(
                url: url,
                callbackURLScheme: SpotifyImportConfig.callbackScheme
            ) { callbackURL, error in
                if let error {
                    if let sessionError = error as? ASWebAuthenticationSessionError,
                       sessionError.code == .canceledLogin {
                        gate.finish(.failure(SpotifyImportError.cancelled))
                    } else {
                        gate.finish(.failure(SpotifyImportError.network))
                    }
                    return
                }
                guard let callbackURL,
                      let components = URLComponents(url: callbackURL, resolvingAgainstBaseURL: false)
                else {
                    gate.finish(.failure(SpotifyImportError.invalidCallback))
                    return
                }
                let items = components.queryItems ?? []
                if let denied = items.first(where: { $0.name == "error" })?.value {
                    gate.finish(.failure(SpotifyImportError.denied(denied)))
                    return
                }
                guard let code = items.first(where: { $0.name == "code" })?.value,
                      !code.isEmpty,
                      let state = items.first(where: { $0.name == "state" })?.value,
                      state == pkce.state
                else {
                    gate.finish(.failure(SpotifyImportError.invalidCallback))
                    return
                }
                gate.finish(.success(SpotifyAuthCode(code: code, verifier: pkce.verifier)))
            }
            session.presentationContextProvider = self
            session.prefersEphemeralWebBrowserSession = false
            self.session = session
            if !session.start() {
                gate.finish(.failure(SpotifyImportError.invalidResponse))
            }
        }
    }

    func presentationAnchor(for session: ASWebAuthenticationSession) -> ASPresentationAnchor {
        let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        if let keyWindow = scenes.flatMap(\.windows).first(where: \.isKeyWindow) {
            return keyWindow
        }
        if let window = scenes.flatMap(\.windows).first {
            return window
        }
        return UIWindow(frame: CGRect(x: 0, y: 0, width: 320, height: 480))
    }
}

/// Resumes the continuation at most once, even if the session calls back and
/// `start()` fails in the same run.
private final class AuthCodeGate: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<SpotifyAuthCode, Error>?

    init(_ continuation: CheckedContinuation<SpotifyAuthCode, Error>) {
        self.continuation = continuation
    }

    func finish(_ result: Result<SpotifyAuthCode, Error>) {
        lock.lock()
        let pending = continuation
        continuation = nil
        lock.unlock()
        pending?.resume(with: result)
    }
}
