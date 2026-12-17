import SwiftUI

/// Soft, animated blobs for tab screens. It sits behind content and pulls
/// its colors from the current track's palette.
struct AmbientBackground: View {
    let palette: ArtworkPalette

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var animate = false

    var body: some View {
        GeometryReader { proxy in
            let width = proxy.size.width
            let height = proxy.size.height
            let strength = colorScheme == .dark ? 0.36 : 0.22

            ZStack {
                Color(.systemBackground)

                if !reduceTransparency {
                    Circle()
                        .fill(palette.primary.color)
                        .frame(width: width * 0.95, height: width * 0.95)
                        .blur(radius: 95)
                        .opacity(strength)
                        .offset(
                            x: animate ? width * 0.24 : -width * 0.22,
                            y: animate ? -height * 0.10 : -height * 0.02
                        )

                    Circle()
                        .fill(palette.secondary.color)
                        .frame(width: width * 0.85, height: width * 0.85)
                        .blur(radius: 105)
                        .opacity(strength * 0.9)
                        .offset(
                            x: animate ? -width * 0.24 : width * 0.22,
                            y: height * 0.34
                        )

                    Circle()
                        .fill(palette.accent.color)
                        .frame(width: width * 0.58, height: width * 0.58)
                        .blur(radius: 90)
                        .opacity(strength * 0.55)
                        .offset(
                            x: width * 0.16,
                            y: animate ? height * 0.52 : height * 0.30
                        )
                }
            }
            .frame(width: width, height: height)
            .clipped()
        }
        .ignoresSafeArea()
        .onAppear { updateAnimation() }
        .onChange(of: reduceMotion) { _, _ in updateAnimation() }
        .onChange(of: reduceTransparency) { _, _ in updateAnimation() }
        .accessibilityHidden(true)
    }

    private func updateAnimation() {
        guard !reduceMotion, !reduceTransparency else {
            animate = false
            return
        }
        guard !animate else { return }
        withAnimation(.easeInOut(duration: 14).repeatForever(autoreverses: true)) {
            animate = true
        }
    }
}

/// Full-screen background for Now Playing. iOS 18+ gets an animated mesh
/// gradient; iOS 17 gets layered blurred blobs. A scrim keeps text readable.
struct NowPlayingBackground: View {
    let palette: ArtworkPalette

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var animate = false

    var body: some View {
        ZStack {
            if #available(iOS 18.0, *) {
                MeshGradient(
                    width: 3,
                    height: 3,
                    points: meshPoints,
                    colors: meshColors,
                    background: meshColors.first ?? Color.black,
                    smoothsColors: true
                )
            } else {
                fallbackBlobs
            }

            scrim

            if reduceTransparency {
                Color(.systemBackground).opacity(0.86)
            }
        }
        .ignoresSafeArea()
        .onAppear { updateAnimation() }
        .onChange(of: reduceMotion) { _, _ in updateAnimation() }
        .onChange(of: palette) { _, _ in updateAnimation() }
        .accessibilityHidden(true)
    }

    private var isDark: Bool { colorScheme == .dark }

    private var meshPoints: [SIMD2<Float>] {
        let wave: Float = animate ? 1 : -1
        return [
            SIMD2<Float>(0, 0), SIMD2<Float>(0.5 + 0.08 * wave, 0), SIMD2<Float>(1, 0),
            SIMD2<Float>(0, 0.42 - 0.06 * wave),
            SIMD2<Float>(0.52 + 0.10 * wave, 0.48 + 0.08 * wave),
            SIMD2<Float>(1, 0.50 + 0.06 * wave),
            SIMD2<Float>(0, 1), SIMD2<Float>(0.46 - 0.08 * wave, 1), SIMD2<Float>(1, 1)
        ]
    }

    private var meshColors: [Color] {
        let base = isDark ? palette.deep : RGBColor(1, 1, 1)
        let darkAmount = isDark ? 0.10 : 0.45
        let colors: [RGBColor] = [
            palette.primary.mixed(with: base, amount: darkAmount),
            palette.secondary.mixed(with: base, amount: isDark ? 0.16 : 0.22),
            palette.accent.mixed(with: base, amount: isDark ? 0.24 : 0.30),
            palette.primary.mixed(with: base, amount: isDark ? 0.34 : 0.48),
            palette.accent.mixed(with: base, amount: isDark ? 0.08 : 0.16),
            palette.secondary.mixed(with: base, amount: isDark ? 0.20 : 0.30),
            palette.deep.mixed(with: base, amount: isDark ? 0.22 : 0.56),
            palette.primary.mixed(with: base, amount: isDark ? 0.30 : 0.42),
            palette.secondary.mixed(with: base, amount: isDark ? 0.34 : 0.48)
        ]
        return colors.map(\.color)
    }

    private var fallbackBlobs: some View {
        GeometryReader { proxy in
            let w = proxy.size.width
            let h = proxy.size.height
            ZStack {
                (isDark ? palette.deep.color : Color(hex: 0xF4EAF3))
                Circle()
                    .fill(palette.primary.color)
                    .frame(width: w * 1.1, height: w * 1.1)
                    .blur(radius: 90)
                    .opacity(0.85)
                    .offset(x: animate ? w * 0.18 : -w * 0.22, y: -h * 0.22)
                Circle()
                    .fill(palette.accent.color)
                    .frame(width: w * 0.9, height: w * 0.9)
                    .blur(radius: 100)
                    .opacity(0.65)
                    .offset(x: animate ? -w * 0.2 : w * 0.22, y: h * 0.28)
                Circle()
                    .fill(palette.secondary.color)
                    .frame(width: w * 0.7, height: w * 0.7)
                    .blur(radius: 90)
                    .opacity(0.55)
                    .offset(x: w * 0.15, y: animate ? h * 0.46 : h * 0.30)
            }
            .frame(width: w, height: h)
            .clipped()
        }
    }

    private var scrim: some View {
        LinearGradient(
            colors: isDark
                ? [Color.black.opacity(0.26), Color.black.opacity(0.06), Color.black.opacity(0.60)]
                : [Color.white.opacity(0.56), Color.white.opacity(0.44), Color.white.opacity(0.78)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func updateAnimation() {
        guard !reduceMotion, !reduceTransparency else {
            animate = false
            return
        }
        // Restart from the resting shape so a new palette blooms into motion.
        animate = false
        withAnimation(.easeInOut(duration: 11).repeatForever(autoreverses: true)) {
            animate = true
        }
    }
}

#Preview("Ambient Background") {
    AmbientBackground(palette: Theme.ambientPalette)
        .overlay {
            Text("Ambient background")
                .font(Theme.rounded(.title, weight: .bold))
        }
}

#Preview("Now Playing Background") {
    NowPlayingBackground(palette: Theme.ambientPalette)
        .overlay {
            Text("Now Playing background")
                .font(Theme.rounded(.title, weight: .bold))
        }
}
