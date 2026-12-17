import SwiftUI

extension View {
    /// Applies native Liquid Glass on iOS 26+, `.ultraThinMaterial` with a
    /// specular rim on iOS 17–25, and an opaque surface when the listener has
    /// turned on Reduce Transparency.
    func glassSurface<S: Shape>(shape: S, tint: Color? = nil, interactive: Bool = false) -> some View {
        modifier(GlassSurfaceModifier(shape: shape, tint: tint, interactive: interactive))
    }

    func glassSurface(cornerRadius: CGFloat, tint: Color? = nil, interactive: Bool = false) -> some View {
        glassSurface(
            shape: RoundedRectangle(cornerRadius: cornerRadius, style: .continuous),
            tint: tint,
            interactive: interactive
        )
    }

    func glassCapsule(tint: Color? = nil, interactive: Bool = false) -> some View {
        glassSurface(shape: Capsule(style: .continuous), tint: tint, interactive: interactive)
    }
}

struct GlassSurfaceModifier<S: Shape>: ViewModifier {
    let shape: S
    var tint: Color?
    var interactive: Bool

    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @Environment(\.colorScheme) private var colorScheme

    func body(content: Content) -> some View {
        if reduceTransparency {
            content
                .background(Theme.opaqueSurface, in: shape)
                .overlay {
                    shape.stroke(Theme.opaqueBorder, lineWidth: 1)
                }
                .shadow(color: Color.black.opacity(colorScheme == .dark ? 0.32 : 0.12), radius: 14, x: 0, y: 8)
        } else if #available(iOS 26.0, *) {
            content.glassEffect(configuredGlass, in: shape)
        } else {
            content
                .background {
                    ZStack {
                        shape.fill(.ultraThinMaterial)
                        shape.fill(
                            LinearGradient(
                                colors: [
                                    Color.white.opacity(colorScheme == .dark ? 0.14 : 0.36),
                                    Color.white.opacity(0.02)
                                ],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        if let tint {
                            shape.fill(tint.opacity(colorScheme == .dark ? 0.34 : 0.22))
                        }
                    }
                }
                .overlay {
                    shape.stroke(
                        LinearGradient(
                            colors: [
                                Color.white.opacity(colorScheme == .dark ? 0.44 : 0.86),
                                Color.white.opacity(0.08)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
                }
                .shadow(
                    color: Color.black.opacity(colorScheme == .dark ? 0.34 : 0.12),
                    radius: 16,
                    x: 0,
                    y: 8
                )
        }
    }

    @available(iOS 26.0, *)
    private var configuredGlass: Glass {
        var glass = Glass.regular
        if interactive { glass = glass.interactive(true) }
        if let tint { glass = glass.tint(tint) }
        return glass
    }
}

#Preview("Glass Surface") {
    ZStack {
        LinearGradient(
            colors: [Color(hex: 0x27194A), Color(hex: 0xA32A57), Color(hex: 0x154B6B)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()

        VStack(spacing: 20) {
            Text("Regular glass")
                .font(Theme.rounded(.title3, weight: .bold))
                .padding(.horizontal, 26)
                .padding(.vertical, 16)
                .glassCapsule(interactive: true)

            Text("Tinted glass")
                .font(Theme.rounded(.title3, weight: .bold))
                .foregroundStyle(.white)
                .padding(.horizontal, 26)
                .padding(.vertical, 16)
                .glassCapsule(tint: Theme.controlTint, interactive: true)

            Text("Card surface")
                .font(Theme.rounded(.headline, weight: .semibold))
                .padding(24)
                .frame(maxWidth: 300, alignment: .leading)
                .glassSurface(cornerRadius: 26)
        }
        .padding()
    }
}
