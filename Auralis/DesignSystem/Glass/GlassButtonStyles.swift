import SwiftUI

/// Button style used before iOS 26, and whenever a glass-like text button is
/// needed on older systems. On iOS 26+, `glassButtonStyle` uses Apple's
/// native `.glass` and `.glassProminent` styles instead.
struct FallbackGlassButtonStyle: ButtonStyle {
    var prominent: Bool = false

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Theme.rounded(.headline, weight: .semibold))
            .foregroundStyle(prominent ? Color.white : Color.primary)
            .padding(.horizontal, 20)
            .padding(.vertical, 12)
            .background { background }
            .overlay {
                Capsule(style: .continuous)
                    .strokeBorder(borderColor, lineWidth: 0.9)
            }
            .shadow(
                color: Color.black.opacity(prominent ? 0.24 : (colorScheme == .dark ? 0.34 : 0.14)),
                radius: prominent ? 14 : 10,
                x: 0,
                y: 6
            )
            .opacity(configuration.isPressed ? 0.86 : 1)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.spring(response: 0.28, dampingFraction: 0.78), value: configuration.isPressed)
    }

    @ViewBuilder
    private var background: some View {
        if prominent {
            Capsule(style: .continuous).fill(Theme.controlTint)
        } else if reduceTransparency {
            Capsule(style: .continuous).fill(Theme.opaqueSurface)
        } else {
            ZStack {
                Capsule(style: .continuous).fill(.ultraThinMaterial)
                Capsule(style: .continuous).fill(Color.white.opacity(colorScheme == .dark ? 0.10 : 0.28))
            }
        }
    }

    private var borderColor: Color {
        prominent
            ? Color.white.opacity(0.24)
            : Color.white.opacity(colorScheme == .dark ? 0.30 : 0.82)
    }
}

/// Scales content slightly while pressed. Reduce Motion keeps the fade but
/// drops the scale.
struct PressableButtonStyle: ButtonStyle {
    var pressedScale: CGFloat = 0.97

    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(reduceMotion ? 1 : (configuration.isPressed ? pressedScale : 1))
            .opacity(configuration.isPressed ? 0.88 : 1)
            .animation(.spring(response: 0.26, dampingFraction: 0.8), value: configuration.isPressed)
    }
}

extension View {
    /// Applies `.glassProminent` / `.glass` on iOS 26+, or a matching
    /// material-based style on earlier versions. Apply this to a `Button`.
    @ViewBuilder
    func glassButtonStyle(prominent: Bool = false) -> some View {
        if #available(iOS 26.0, *) {
            if prominent {
                self.buttonStyle(.glassProminent)
            } else {
                self.buttonStyle(.glass)
            }
        } else {
            self.buttonStyle(FallbackGlassButtonStyle(prominent: prominent))
        }
    }
}

#Preview("Glass Buttons") {
    ZStack {
        LinearGradient(
            colors: [Color(hex: 0x2A1748), Color(hex: 0x8F2B58)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()

        VStack(spacing: 18) {
            Button {
            } label: {
                Label("Play all", systemImage: "play.fill")
            }
            .glassButtonStyle(prominent: true)

            Button {
            } label: {
                Label("Shuffle", systemImage: "shuffle")
            }
            .glassButtonStyle()

            Button("Fallback style") {
            }
            .buttonStyle(FallbackGlassButtonStyle(prominent: false))
        }
        .padding()
    }
}
