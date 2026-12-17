import SwiftUI

/// First SwiftUI frame matches LaunchScreen.storyboard: dark background, the
/// centered near-black card, and the Auralis logo. Title, segmented bar, and
/// status fade in after the handoff so there is no visible jump.
@MainActor
struct LaunchSplashView: View {
    @ObservedObject var startup: StartupCoordinator
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.accessibilityReduceTransparency) private var reduceTransparency
    @State private var showDetails = false

    private let cardSize = CGSize(width: 320, height: 360)
    private let cardCornerRadius: CGFloat = 28

    var body: some View {
        ZStack {
            Color("LaunchBackground")
                .ignoresSafeArea()

            card
                .frame(width: cardSize.width, height: cardSize.height)
        }
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("launch-splash")
        .onAppear {
            startup.markSplashVisible()
            withAnimation(reduceMotion ? .easeInOut(duration: 0.25) : .easeOut(duration: 0.35)) {
                showDetails = true
            }
        }
    }

    private var card: some View {
        let shape = RoundedRectangle(cornerRadius: cardCornerRadius, style: .continuous)
        return ZStack {
            cardBackground(shape: shape)

            VStack(spacing: 0) {
                Image("LaunchLogo")
                    .resizable()
                    .interpolation(.high)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: 96, height: 96)
                    .accessibilityHidden(true)

                Spacer().frame(height: 24)

                Text("Auralis")
                    .font(.system(.title2, design: .rounded, weight: .bold))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityAddTraits(.isHeader)
                    .accessibilityIdentifier("launch-title")
                    .opacity(showDetails ? 1 : 0)

                Spacer().frame(height: 26)

                SegmentedProgressBar(progress: startup.progress, reduceMotion: reduceMotion)
                    .frame(height: 12)
                    .padding(.horizontal, 26)
                    .accessibilityIdentifier("launch-progress")
                    .opacity(showDetails ? 1 : 0)

                Spacer().frame(height: 14)

                statusArea
                    .padding(.horizontal, 24)
                    .opacity(showDetails ? 1 : 0)

                Spacer(minLength: 0)
            }
            .padding(.top, 44)
        }
        .overlay {
            shape.strokeBorder(Color.white.opacity(0.08), lineWidth: 1)
        }
        .clipShape(shape)
    }

    @ViewBuilder
    private func cardBackground(shape: RoundedRectangle) -> some View {
        ZStack {
            shape.fill(Color(hex: 0x0F1115))

            if #available(iOS 26.0, *) {
                if !reduceTransparency {
                    shape.fill(
                        LinearGradient(
                            colors: [
                                Color(hex: 0x1B2433).opacity(0.55),
                                Color(hex: 0x0F1115).opacity(0.0)
                            ],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                    .glassEffect(.regular.tint(Color(hex: 0x0F1115).opacity(0.35)), in: shape)
                    .opacity(showDetails ? 1 : 0)
                    .allowsHitTesting(false)
                }
            } else if !reduceTransparency {
                ZStack {
                    shape.fill(.ultraThinMaterial)
                    shape.fill(Color(hex: 0x0F1115).opacity(0.55))
                }
                .opacity(showDetails ? 1 : 0)
                .allowsHitTesting(false)
            }
        }
    }

    private var statusArea: some View {
        VStack(spacing: 6) {
            ZStack {
                Text(startup.statusText)
                    .font(.system(.subheadline, design: .rounded, weight: .medium))
                    .foregroundStyle(Color(hex: 0xA7ADB8))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .minimumScaleFactor(0.8)
                    .fixedSize(horizontal: false, vertical: true)
                    .id(startup.statusText)
                    .transition(statusTransition)
                    .accessibilityIdentifier("launch-status")
            }
            .frame(minHeight: 22)
            .animation(
                reduceMotion ? .easeInOut(duration: 0.2) : .easeInOut(duration: 0.22),
                value: startup.statusText
            )

            if let failureMessage = startup.failureMessage {
                Text(failureMessage)
                    .font(.system(.caption, design: .rounded, weight: .medium))
                    .foregroundStyle(Color(hex: 0xF6C177))
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
                    .accessibilityIdentifier("launch-failure")
            }

            if startup.showSlowHint {
                Text("Taking longer than usual…")
                    .font(.system(.caption2, design: .rounded, weight: .medium))
                    .foregroundStyle(Color(hex: 0xC7CBD3))
                    .multilineTextAlignment(.center)
                    .transition(.opacity)
                    .accessibilityIdentifier("launch-slow-hint")
            }
        }
        .animation(.easeInOut(duration: 0.2), value: startup.failureMessage)
        .animation(.easeInOut(duration: 0.2), value: startup.showSlowHint)
    }

    private var statusTransition: AnyTransition {
        if reduceMotion {
            return .opacity
        }
        return .asymmetric(
            insertion: .opacity.combined(with: .offset(y: 6)),
            removal: .opacity.combined(with: .offset(y: -6))
        )
    }
}

/// Thirty small rounded segments. Real progress fills left to right with a
/// bright cyan-blue leading edge and a soft glow trail. When progress is
/// unknown it loops a 3–5 segment wave; Reduce Motion shows a plain fill.
struct SegmentedProgressBar: View {
    let progress: Double?
    let reduceMotion: Bool
    var segmentCount: Int = 30

    @State private var sweepPhase: CGFloat = 0

    private let idleColor = Color(hex: 0x1E3B46)
    private let activeColor = Color(hex: 0x4CC9F0)
    private let glowColor = Color(hex: 0x38BDF8)

    var body: some View {
        HStack(spacing: 4) {
            ForEach(0..<segmentCount, id: \.self) { index in
                segment(at: index)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Startup progress")
        .accessibilityValue(accessibilityValue)
        .onAppear { startSweepIfNeeded() }
        .onChange(of: progress) { _, _ in startSweepIfNeeded() }
    }

    private struct SegmentState {
        var color: Color
        var glowColor: Color
        var glowRadius: CGFloat
    }

    private func segment(at index: Int) -> some View {
        let state = segmentState(at: index)
        return RoundedRectangle(cornerRadius: 3, style: .continuous)
            .fill(state.color)
            .frame(maxWidth: .infinity)
            .frame(height: 12)
            .shadow(color: state.glowColor, radius: state.glowRadius, x: 0, y: 0)
    }

    private func segmentState(at index: Int) -> SegmentState {
        if let progress {
            let clamped = min(max(progress, 0), 1)
            let filled = Int((clamped * Double(segmentCount)).rounded(.down))
            guard index < filled else {
                return SegmentState(color: idleColor, glowColor: .clear, glowRadius: 0)
            }
            let distanceFromEdge = filled - 1 - index
            let glow = max(0, 1 - Double(distanceFromEdge) / 4)
            return SegmentState(
                color: activeColor,
                glowColor: glowColor.opacity(0.25 + 0.55 * glow),
                glowRadius: CGFloat(1 + 5 * glow)
            )
        }

        guard !reduceMotion else {
            return SegmentState(color: idleColor, glowColor: .clear, glowRadius: 0)
        }

        let waveCenter = Double(sweepPhase) * Double(segmentCount + 4) - 2
        let distance = Double(index) - waveCenter

        if distance >= -2.5, distance <= 1.5 {
            let intensity = max(0, 1 - abs(distance) / 2.5)
            return SegmentState(
                color: activeColor.opacity(0.55 + 0.45 * intensity),
                glowColor: glowColor.opacity(0.35 + 0.5 * intensity),
                glowRadius: CGFloat(2 + 5 * intensity)
            )
        }

        if distance < -2.5, distance >= -6 {
            let trail = 1 - (abs(distance) - 2.5) / 3.5
            return SegmentState(
                color: activeColor.opacity(0.25 * trail),
                glowColor: glowColor.opacity(0.18 * trail),
                glowRadius: CGFloat(2 * trail)
            )
        }

        return SegmentState(color: idleColor, glowColor: .clear, glowRadius: 0)
    }

    private var accessibilityValue: String {
        if let progress {
            let percent = Int((min(max(progress, 0), 1) * 100).rounded())
            return "\(percent) percent"
        }
        return "In progress"
    }

    private func startSweepIfNeeded() {
        guard progress == nil, !reduceMotion else { return }
        sweepPhase = 0
        withAnimation(.linear(duration: 1.5).repeatForever(autoreverses: false)) {
            sweepPhase = 1
        }
    }
}

@MainActor
private struct LaunchSplashPreviewHost: View {
    @StateObject private var startup: StartupCoordinator

    init() {
        let library = LibraryStore(fileURL: nil)
        let lyricsSettings = LyricsSettingsStore(fileURL: nil, observeRoute: false)
        let player = PlayerStore(library: library, stateURL: nil, loadImmediately: false)
        _startup = StateObject(
            wrappedValue: StartupCoordinator(
                library: library,
                lyricsSettings: lyricsSettings,
                player: player
            )
        )
    }

    var body: some View {
        LaunchSplashView(startup: startup)
    }
}

#Preview("Launch Splash") {
    LaunchSplashPreviewHost()
}
