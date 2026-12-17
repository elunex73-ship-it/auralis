import SwiftUI

/// Drag-to-seek progress bar with time labels and VoiceOver adjustable actions.
struct ScrubBar: View {
    let position: TimeInterval
    let duration: TimeInterval
    let onSeek: (TimeInterval) -> Void

    @State private var dragFraction: Double?

    private var fraction: Double {
        if let dragFraction { return dragFraction }
        guard duration > 0 else { return 0 }
        return min(max(position / duration, 0), 1)
    }

    private var displayedTime: TimeInterval {
        guard duration > 0 else { return 0 }
        return fraction * duration
    }

    var body: some View {
        VStack(spacing: 8) {
            GeometryReader { proxy in
                let width = max(proxy.size.width, 1)
                let thumbSize: CGFloat = 16

                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.primary.opacity(0.16))
                        .frame(height: 6)

                    Capsule()
                        .fill(Theme.accentGradient)
                        .frame(width: max(0, width * fraction), height: 6)

                    Circle()
                        .fill(Color.white)
                        .frame(width: thumbSize, height: thumbSize)
                        .shadow(color: Color.black.opacity(0.28), radius: 4, x: 0, y: 2)
                        .overlay {
                            Circle().stroke(Color.black.opacity(0.08), lineWidth: 0.5)
                        }
                        .offset(x: min(max(0, width * fraction - thumbSize / 2), max(0, width - thumbSize)))
                }
                .frame(height: 28)
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            dragFraction = min(max(value.location.x / width, 0), 1)
                        }
                        .onEnded { value in
                            let newFraction = min(max(value.location.x / width, 0), 1)
                            dragFraction = nil
                            let target = newFraction * max(duration, 0)
                            Haptics.soft()
                            onSeek(target)
                        }
                )
            }
            .frame(height: 28)

            HStack {
                Text(TimeFormat.string(from: displayedTime))
                    .accessibilityHidden(true)
                Spacer()
                Text("-\(TimeFormat.string(from: max(0, duration - displayedTime)))")
                    .accessibilityHidden(true)
            }
            .font(.caption.monospacedDigit())
            .foregroundStyle(.secondary)
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Playback position")
        .accessibilityValue("\(TimeFormat.spoken(from: displayedTime)) of \(TimeFormat.spoken(from: duration))")
        .accessibilityHint("Adjust to seek ten seconds.")
        .accessibilityAdjustableAction { direction in
            let step: TimeInterval = 10
            switch direction {
            case .increment:
                onSeek(min(max(position + step, 0), max(duration, 0)))
            case .decrement:
                onSeek(max(position - step, 0))
            @unknown default:
                break
            }
        }
    }
}

#Preview("Scrub Bar") {
    ScrubBar(position: 74, duration: 212, onSeek: { _ in })
        .padding()
        .background(Color(.systemBackground))
}
