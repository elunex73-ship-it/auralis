import Foundation

enum CatalogError: LocalizedError, Equatable, Sendable {
    case offline
    case timedOut
    case busy
    case server
    case notFound
    case decoding
    case invalidURL

    var errorDescription: String? {
        switch self {
        case .offline:
            return "You're offline and this page isn't saved yet. Connect to the internet and try again."
        case .timedOut:
            return "The catalog took too long to answer. Check your connection and try again."
        case .busy:
            return "The catalog is busy right now. Try again in a moment."
        case .server:
            return "Audius is having trouble right now. Try again in a moment."
        case .notFound:
            return "This item is no longer available on Audius."
        case .decoding:
            return "The catalog returned data Auralis could not read."
        case .invalidURL:
            return "Auralis could not build the catalog address."
        }
    }

    static func from(statusCode: Int) -> CatalogError {
        switch statusCode {
        case 404: return .notFound
        case 429: return .busy
        case 500...599: return .server
        default: return .server
        }
    }

    static func from(_ error: Error) -> CatalogError {
        if let catalogError = error as? CatalogError { return catalogError }

        if let urlError = error as? URLError {
            switch urlError.code {
            case .notConnectedToInternet, .dataNotAllowed, .cannotConnectToHost,
                 .cannotFindHost, .dnsLookupFailed, .internationalRoamingOff:
                return .offline
            case .timedOut, .networkConnectionLost:
                return .timedOut
            default:
                return .offline
            }
        }

        let nsError = error as NSError
        if nsError.domain == NSURLErrorDomain {
            return nsError.code == NSURLErrorTimedOut ? .timedOut : .offline
        }
        if error is DecodingError { return .decoding }
        return .offline
    }
}
