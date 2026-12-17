import SwiftUI

/// Floating glass tab bar for iOS 17–25. iOS 26 uses the system TabView with
/// Liquid Glass instead.
struct GlassTabBar: View {
    @Binding var selection: AppTab

    @Namespace private var pillNamespace
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        HStack(spacing: 2) {
            ForEach(AppTab.allCases) { tab in
                let selected = selection == tab

                Button {
                    guard !selected else { return }
                    Haptics.selection()
                    if reduceMotion {
                        selection = tab
                    } else {
                        withAnimation(.spring(response: 0.36, dampingFraction: 0.8)) {
                            selection = tab
                        }
                    }
                } label: {
                    VStack(spacing: 4) {
                        Image(systemName: tab.systemImage)
                            .font(.system(size: 19, weight: .semibold))
                            .frame(height: 22)
                        Text(tab.title)
                            .font(.system(size: 11, weight: .semibold, design: .rounded))
                            .lineLimit(1)
                            .minimumScaleFactor(0.8)
                    }
                    .foregroundStyle(selected ? Theme.accent : Color.secondary)
                    .frame(maxWidth: .infinity)
                    .frame(height: 54)
                    .background {
                        if selected {
                            Capsule(style: .continuous)
                                .fill(Theme.accent.opacity(0.15))
                                .matchedGeometryEffect(id: "selectedTab", in: pillNamespace)
                        }
                    }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(tab.title)
                .accessibilityValue(selected ? "Selected" : "")
                .accessibilityHint(selected ? "Current tab" : "Switches to the \(tab.title) tab.")
                .accessibilityAddTraits(selected ? [.isSelected] : [])
            }
        }
        .padding(6)
        .glassSurface(shape: Capsule(style: .continuous))
    }
}

private struct GlassTabBarPreviewHost: View {
    @State private var selection: AppTab = .listen

    var body: some View {
        VStack {
            Spacer()
            GlassTabBar(selection: $selection)
                .padding(.horizontal, 24)
                .padding(.bottom, 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(
            LinearGradient(
                colors: [Color(hex: 0x1D1233), Color(hex: 0x7A1F45), Color(hex: 0x15506B)],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        )
        .tint(Theme.accent)
    }
}

#Preview("Glass Tab Bar") {
    GlassTabBarPreviewHost()
}
