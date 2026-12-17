import Combine
import Foundation

/// Sheets and tab selection owned above the main shell, so a theme change can
/// redraw the whole app without closing an open Profile or Settings sheet or
/// losing the selected tab.
enum AppSheet: String, Identifiable, Sendable {
    case profile
    case settings

    var id: String { rawValue }
}

@MainActor
final class AppUIState: ObservableObject {
    @Published var selectedTab: AppTab = .listen
    @Published var activeSheet: AppSheet?
    @Published var settingsLyrics: Lyrics?

    func openProfile() {
        activeSheet = .profile
    }

    func openSettings(currentLyrics: Lyrics? = nil) {
        settingsLyrics = currentLyrics
        activeSheet = .settings
    }

    func closeSheet() {
        activeSheet = nil
    }
}
