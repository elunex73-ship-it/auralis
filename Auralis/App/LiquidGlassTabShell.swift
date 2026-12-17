import SwiftUI

/// iOS 26 shell. The system TabView draws the floating Liquid Glass tab bar,
/// minimizes it while the listener scrolls, and hosts the mini-player in the
/// native bottom accessory slot.
@available(iOS 26.0, *)
struct LiquidGlassTabShell: View {
    @Binding var selection: AppTab
    let showMiniPlayer: Bool
    let namespace: Namespace.ID
    let onExpandMiniPlayer: () -> Void

    var body: some View {
        TabView(selection: $selection) {
            Tab("Listen", systemImage: AppTab.listen.systemImage, value: AppTab.listen) {
                ListenNowView()
            }
            Tab("Browse", systemImage: AppTab.browse.systemImage, value: AppTab.browse) {
                BrowseView()
            }
            Tab("Search", systemImage: AppTab.search.systemImage, value: AppTab.search) {
                SearchView()
            }
            Tab("Library", systemImage: AppTab.library.systemImage, value: AppTab.library) {
                LibraryView()
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tabViewBottomAccessory {
            if showMiniPlayer {
                MiniPlayerBar(namespace: namespace, onExpand: onExpandMiniPlayer)
                    .padding(.horizontal, 6)
            }
        }
    }
}

@available(iOS 26.0, *)
private struct LiquidGlassTabShellPreviewHost: View {
    @Namespace private var namespace
    @State private var selection: AppTab = .listen

    var body: some View {
        LiquidGlassTabShell(
            selection: $selection,
            showMiniPlayer: true,
            namespace: namespace,
            onExpandMiniPlayer: {}
        )
    }
}

#Preview("Liquid Glass Tab Shell") {
    if #available(iOS 26.0, *) {
        PreviewShell { _, _ in
            LiquidGlassTabShellPreviewHost()
        }
    } else {
        Text("Liquid Glass requires iOS 26.")
    }
}
