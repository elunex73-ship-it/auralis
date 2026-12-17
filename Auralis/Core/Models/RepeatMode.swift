import Foundation

enum RepeatMode: String, Codable, CaseIterable, Sendable {
    case off
    case all
    case one

    /// The next mode when the listener taps the repeat control.
    var next: RepeatMode {
        switch self {
        case .off: return .all
        case .all: return .one
        case .one: return .off
        }
    }

    var label: String {
        switch self {
        case .off: return "Repeat off"
        case .all: return "Repeat all"
        case .one: return "Repeat one"
        }
    }

    var systemImage: String {
        self == .one ? "repeat.1" : "repeat"
    }
}
