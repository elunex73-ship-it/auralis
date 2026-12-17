import Combine
import SwiftUI
import UIKit

/// iOS 17–25 shell. It replaces the system tab bar with a floating glass bar
/// and a floating mini-player, and keeps all four tabs alive so scroll and
/// navigation state survive tab switches.
struct ClassicTabShell: View {
    @Binding var selection: AppTab
    let showMiniPlayer: Bool
    let namespace: Namespace.ID
    let onExpandMiniPlayer: () -> Void

    @State private var isKeyboardVisible = false

    var body: some View {
        ZStack {
            tabContent(.listen) { ListenNowView() }
            tabContent(.browse) { BrowseView() }
            tabContent(.search) { SearchView() }
            tabContent(.library) { LibraryView() }
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            if !isKeyboardVisible {
                VStack(spacing: 8) {
                    if showMiniPlayer {
                        MiniPlayerBar(namespace: namespace, onExpand: onExpandMiniPlayer)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .glassSurface(cornerRadius: 26)
                            .padding(.horizontal, 14)
                    }

                    GlassTabBar(selection: $selection)
                        .padding(.horizontal, 22)
                        .padding(.bottom, 4)
                }
                .padding(.top, 4)
            }
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillShowNotification)) { _ in
            isKeyboardVisible = true
        }
        .onReceive(NotificationCenter.default.publisher(for: UIResponder.keyboardWillHideNotification)) { _ in
            isKeyboardVisible = false
        }
    }

    @ViewBuilder
    private func tabContent<Content: View>(
        _ tab: AppTab,
        @ViewBuilder content: () -> Content
    ) -> some View {
        let isActive = selection == tab
        content()
            .opacity(isActive ? 1 : 0)
            .allowsHitTesting(isActive)
            .accessibilityHidden(!isActive)
            .zIndex(isActive ? 1 : 0)
    }
}

private struct ClassicTabShellPreviewHost: View {
    @Namespace private var namespace
    @State private var selection: AppTab = .listen

    var body: some View {
        ClassicTabShell(
            selection: $selection,
            showMiniPlayer: true,
            namespace: namespace,
            onExpandMiniPlayer: {}
        )
    }
}

#Preview("Classic Tab Shell") {
    PreviewShell { _, _ in
        ClassicTabShellPreviewHost()
    }
}
