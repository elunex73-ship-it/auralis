import Combine
import Foundation

/// Persists the listener's color theme and publishes changes so the app can
/// redraw with the new colors.
@MainActor
final class ThemeStore: ObservableObject {
    @Published private(set) var theme: AppTheme

    private let fileURL: URL?

    private struct Snapshot: Codable, Sendable {
        var theme: AppTheme = .rose
    }

    init(fileURL: URL? = Persistence.themeURL()) {
        self.fileURL = fileURL
        var initial = AppTheme.rose
        if let fileURL,
           let data = try? Data(contentsOf: fileURL),
           let snapshot = try? JSONDecoder().decode(Snapshot.self, from: data),
           AppTheme.allCases.contains(snapshot.theme) {
            initial = snapshot.theme
        }
        self.theme = initial
        Theme.appTheme = initial
    }

    func select(_ newTheme: AppTheme) {
        guard newTheme != theme else { return }
        theme = newTheme
        Theme.appTheme = newTheme
        save()
    }

    private func save() {
        guard let fileURL else { return }
        let snapshot = Snapshot(theme: theme)
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        try? FileManager.default.createDirectory(
            at: fileURL.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        try? data.write(to: fileURL, options: [.atomic])
    }
}
