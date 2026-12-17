import SwiftUI

/// Root container. The splash is the first view on screen; the main UI is
/// created only after startup finishes, then cross-fades in over the splash.
@MainActor
struct AppRootView: View {
    @EnvironmentObject private var startup: StartupCoordinator
    @EnvironmentObject private var theme: ThemeStore
    @EnvironmentObject private var ui: AppUIState
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            if startup.isFinished {
                RootView()
                    .id(theme.theme)
                    .transition(.opacity)
                    .accessibilityElement(children: .contain)
                    .accessibilityIdentifier("main-ui")
            } else {
                LaunchSplashView(startup: startup)
                    .transition(.opacity)
                    .zIndex(1)
            }
        }
        .animation(
            reduceMotion ? .easeInOut(duration: 0.2) : .easeInOut(duration: 0.35),
            value: startup.isFinished
        )
        .onAppear {
            startup.start()
        }
        .sheet(item: $ui.activeSheet) { sheet in
            switch sheet {
            case .profile:
                ProfileView()
            case .settings:
                SettingsView(currentLyrics: ui.settingsLyrics)
            }
        }
    }
}
