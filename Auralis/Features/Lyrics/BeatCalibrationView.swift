import Foundation
import SwiftUI

/// Optional "tap to the beat" calibration. Music pauses while the click loop
/// plays through the current output, then resumes on exit if it was playing.
/// The measured offset is applied to the current output profile.
@MainActor
struct BeatCalibrationView: View {
    @EnvironmentObject private var settings: LyricsSettingsStore
    @EnvironmentObject private var player: PlayerStore

    @StateObject private var engine = BeatCalibrationEngine()
    @State private var wasPlaying = false
    @State private var didApply = false

    var body: some View {
        ZStack {
            AmbientBackground(palette: player.palette)

            ScrollView {
                VStack(spacing: 18) {
                    instructionsCard
                    tapPad
                    controls
                    measurementCard
                    applySection
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.top, 8)
                .padding(.bottom, 36)
            }
        }
        .navigationTitle("Tap to the Beat")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            wasPlaying = player.isPlaying
            if player.isPlaying {
                player.pause()
            }
        }
        .onDisappear {
            engine.stop()
            if wasPlaying {
                player.resume()
            }
        }
    }

    // MARK: - Sections

    private var instructionsCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 8) {
                Label("Calibrate your output", systemImage: "metronome")
                    .font(Theme.rounded(.headline, weight: .bold))
                Text("Tap the pad on each click. Use the output you listen with (for example Bluetooth) so the measured delay matches what you hear. Music pauses while you calibrate and resumes when you leave.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var tapPad: some View {
        Button {
            if engine.isRunning {
                engine.registerTap()
                Haptics.tap()
            } else {
                engine.start()
                didApply = false
                Haptics.tap()
            }
        } label: {
            VStack(spacing: 12) {
                Image(systemName: engine.isRunning ? "hand.tap.fill" : "metronome.fill")
                    .font(.system(size: 42, weight: .semibold))
                    .foregroundStyle(engine.isRunning ? Theme.accent : Color.primary)
                    .accessibilityHidden(true)

                Text(engine.isRunning ? "Tap on each click" : "Start calibration")
                    .font(Theme.rounded(.title3, weight: .bold))
                    .foregroundStyle(.primary)

                Text(engine.isRunning ? "\(engine.tapCount) taps" : "A click plays once per second.")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
            }
            .frame(maxWidth: .infinity)
            .frame(minHeight: 220)
            .contentShape(RoundedRectangle(cornerRadius: 32, style: .continuous))
        }
        .buttonStyle(PressableButtonStyle(pressedScale: 0.97))
        .glassSurface(
            cornerRadius: 32,
            tint: engine.isRunning ? Theme.controlTint.opacity(0.35) : nil,
            interactive: true
        )
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(engine.isRunning ? "Calibration pad" : "Start calibration")
        .accessibilityValue("\(engine.tapCount) taps")
        .accessibilityHint(engine.isRunning ? "Double tap on each click." : "Double tap to start the click track.")
    }

    private var controls: some View {
        HStack(spacing: 12) {
            if engine.isRunning {
                Button("Stop") {
                    Haptics.soft()
                    engine.stop()
                }
                .glassButtonStyle()
            }

            Button("Reset taps") {
                Haptics.soft()
                engine.reset()
                didApply = false
            }
            .glassButtonStyle()
            .disabled(engine.tapCount == 0 && engine.measuredDelta == nil)
        }
    }

    private var measurementCard: some View {
        GlassCard {
            VStack(alignment: .leading, spacing: 12) {
                measurementRow("Taps", "\(engine.tapCount)")
                Divider()
                measurementRow(
                    "Measured offset",
                    engine.measuredDelta.map { String(format: "%+.2f s", $0) } ?? "—"
                )
                Divider()
                measurementRow("Output", settings.currentOutputProfile.title)
                Divider()
                measurementRow(
                    "Current output delay",
                    String(format: "%+.2f s", settings.outputDelay(for: settings.currentOutputProfile))
                )

                if let error = engine.errorMessage {
                    ErrorBanner(message: error, style: .error)
                        .padding(.top, 4)
                }

                Text("The measured offset includes your reaction time. Apply it, then fine-tune with the slider in Settings if needed.")
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.top, 4)
            }
        }
    }

    @ViewBuilder
    private var applySection: some View {
        if let delta = engine.measuredDelta {
            VStack(spacing: 10) {
                Button {
                    settings.setOutputDelay(delta, for: settings.currentOutputProfile)
                    Haptics.success()
                    didApply = true
                } label: {
                    Label(
                        "Apply \(String(format: "%+.2f s", delta)) to \(settings.currentOutputProfile.title)",
                        systemImage: "checkmark.circle"
                    )
                    .frame(maxWidth: .infinity)
                }
                .glassButtonStyle(prominent: true)
                .disabled(engine.tapCount < 2)
                .accessibilityHint("Sets the output delay for the current audio output.")

                if engine.tapCount < 2 {
                    Text("Tap at least twice to measure an offset.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                } else if didApply {
                    Text("Applied to \(settings.currentOutputProfile.title).")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                }
            }
        } else {
            Text("Tap at least twice to measure an offset.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
    }

    private func measurementRow(_ label: String, _ value: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Text(label)
                .font(.subheadline)
                .foregroundStyle(.secondary)
            Spacer(minLength: 12)
            Text(value)
                .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                .multilineTextAlignment(.trailing)
        }
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(label): \(value)")
    }
}

#Preview("Beat Calibration") {
    PreviewShell { _, _ in
        NavigationStack {
            BeatCalibrationView()
        }
    }
}
