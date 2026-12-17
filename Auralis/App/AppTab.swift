import Foundation

/// The four top-level destinations. Used by the native iOS 26 TabView and
/// by the custom floating glass tab bar on iOS 17–25.
enum AppTab: String, CaseIterable, Identifiable, Hashable, Sendable {
    case listen
    case browse
    case search
    case library

    var id: String { rawValue }

    var title: String {
        switch self {
        case .listen: return "Listen"
        case .browse: return "Browse"
        case .search: return "Search"
        case .library: return "Library"
        }
    }

    var systemImage: String {
        switch self {
        case .listen: return "sparkles"
        case .browse: return "square.grid.2x2.fill"
        case .search: return "magnifyingglass"
        case .library: return "books.vertical.fill"
        }
    }
}
