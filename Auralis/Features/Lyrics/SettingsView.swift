import Foundation
import SwiftUI

/// Lyric settings: style, per-song and per-output delay, provider order and
/// links to beat calibration and credits. Opened from the Library toolbar or
/// the lyrics top bar.
@MainActor
struct SettingsView: View {
    var currentLyrics: Lyrics? = nil
    /// True when pushed inside Profile's navigation stack instead of shown as
    /// its own sheet. Embedded mode has no NavigationStack or Done button.
    var embedded: Bool = false

    @EnvironmentObject private var settings: LyricsSettingsStore
    @EnvironmentObject private var player: PlayerStore
    @EnvironmentObject private var theme: ThemeStore
    @Environment(\.dismiss) private var dismiss

    @State private var selectedProfile: LyricsOutputProfile = .speaker

    var body: some View {
        Group {
            if embedded {
                settingsContent
            } else {
                NavigationStack {
                    settingsContent
                        .toolbar {
                            ToolbarItem(placement: .topBarTrailing) {
                                Button("Done") {
                                    dismiss()
                                }
                                .fontWeight(.semibold)
                            }
                        }
                }
            }
        }
        .onAppear {
            selectedProfile = settings.currentOutputProfile
        }
        .onChange(of: settings.currentOutputProfile) { _, newValue in
            selectedProfile = newValue
        }
    }

    private var settingsContent: some View {
        ZStack {
            AmbientBackground(palette: Theme.ambientPalette)

            ScrollView {
                VStack(alignment: .leading, spacing: 22) {
                    appearanceSection
                    styleSection
                    timingSection
                    providersSection
                    creditsSection
                    privacyNote
                }
                .padding(.horizontal, Theme.pagePadding)
                .padding(.top, 8)
                .padding(.bottom, 36)
            }
        }
        .navigationTitle("Settings")
        .navigationBarTitleDisplayMode(.inline)
    }

    // MARK: - Color theme

    private var appearanceSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Color theme",
                subtitle: "Pick the accent and background colors for the app."
            )

            LazyVGrid(
                columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)],
                spacing: 12
            ) {
                ForEach(AppTheme.allCases) { option in
                    themeOption(option)
                }
            }
        }
    }

    private func themeOption(_ option: AppTheme) -> some View {
        let selected = theme.theme == option
        return Button {
            Haptics.selection()
            withAnimation(.easeInOut(duration: 0.25)) {
                theme.select(option)
            }
        } label: {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 6) {
                    Circle()
                        .fill(
                            LinearGradient(
                                colors: [Color(hex: option.accentLight), Color(hex: option.gradientEnd)],
                                startPoint: .topLeading,
                                endPoint: .bottomTrailing
                            )
                        )
                        .frame(width: 24, height: 24)
                    Circle()
                        .fill(Color(hex: option.gradientEnd))
                        .frame(width: 14, height: 14)
                    Spacer(minLength: 4)
                    Image(systemName: selected ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 18, weight: .semibold))
                        .foregroundStyle(selected ? Theme.accent : Color.secondary.opacity(0.45))
                }

                Text(option.displayName)
                    .font(Theme.rounded(.headline, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(option.tagline)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(selected ? Theme.accent.opacity(0.16) : Color.white.opacity(0.06))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .strokeBorder(
                        selected ? Theme.accent : Color.primary.opacity(0.10),
                        lineWidth: selected ? 1.5 : 1
                    )
            )
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(option.displayName) theme. \(option.tagline)")
        .accessibilityAddTraits(selected ? [.isSelected] : [])
    }

    // MARK: - Style

    private var styleSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Lyric style",
                subtitle: "Choose how much of the lyric is shown."
            )

            GlassCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(LyricsStyle.allCases.enumerated()), id: \.element.id) { index, style in
                        Button {
                            Haptics.selection()
                            settings.style = style
                        } label: {
                            HStack(spacing: 12) {
                                Image(systemName: style.symbolName)
                                    .font(.system(size: 17, weight: .semibold))
                                    .foregroundStyle(settings.style == style ? Theme.accent : Color.secondary)
                                    .frame(width: 28)

                                VStack(alignment: .leading, spacing: 2) {
                                    Text(style.title)
                                        .font(Theme.rounded(.headline, weight: .semibold))
                                        .foregroundStyle(.primary)
                                    Text(style.subtitle)
                                        .font(.footnote)
                                        .foregroundStyle(.secondary)
                                        .multilineTextAlignment(.leading)
                                        .fixedSize(horizontal: false, vertical: true)
                                }

                                Spacer(minLength: 8)

                                Image(systemName: settings.style == style ? "checkmark.circle.fill" : "circle")
                                    .font(.system(size: 20, weight: .semibold))
                                    .foregroundStyle(settings.style == style ? Theme.accent : Color.secondary.opacity(0.45))
                            }
                            .padding(14)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                        .accessibilityElement(children: .combine)
                        .accessibilityLabel("\(style.title) style. \(style.subtitle)")
                        .accessibilityAddTraits(settings.style == style ? [.isSelected] : [])

                        if index < LyricsStyle.allCases.count - 1 {
                            Divider()
                                .padding(.leading, 54)
                        }
                    }
                }
            }
        }
    }

    // MARK: - Timing

    private var timingSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Timing",
                subtitle: "Shift lyrics to match what you hear."
            )

            GlassCard {
                VStack(alignment: .leading, spacing: 16) {
                    if let track = player.currentTrack {
                        DelayControl(
                            title: "This song",
                            subtitle: track.displayTitle,
                            value: Binding(
                                get: { settings.songDelay(for: track.id) },
                                set: { settings.setSongDelay($0, for: track.id) }
                            ),
                            onReset: { settings.resetSongDelay(for: track.id) }
                        )
                        Divider()
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        HStack(alignment: .firstTextBaseline) {
                            Label("Output delay", systemImage: "hifispeaker.2")
                                .font(Theme.rounded(.subheadline, weight: .semibold))
                            Spacer(minLength: 8)
                            Text("Detected: \(settings.currentOutputProfile.title)")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }

                        Picker("Output profile", selection: $selectedProfile) {
                            ForEach(LyricsOutputProfile.allCases) { profile in
                                Text(profile.title).tag(profile)
                            }
                        }
                        .pickerStyle(.menu)
                        .tint(Theme.accent)
                        .accessibilityLabel("Output profile to adjust")
                        .accessibilityValue(selectedProfile.title)

                        DelayControl(
                            title: selectedProfile.title,
                            subtitle: "Saved for this output type.",
                            value: Binding(
                                get: { settings.outputDelay(for: selectedProfile) },
                                set: { settings.setOutputDelay($0, for: selectedProfile) }
                            ),
                            onReset: { settings.setOutputDelay(0, for: selectedProfile) }
                        )
                    }

                    Text("Positive values show lyrics later. Bluetooth audio usually needs a small positive delay.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)

                    Divider()

                    NavigationLink {
                        BeatCalibrationView()
                    } label: {
                        SettingsLinkRow(
                            icon: "metronome",
                            title: "Tap to the beat",
                            subtitle: "Measure output delay with a click track."
                        )
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Providers

    private var providersSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHeader(
                title: "Lyric sources",
                subtitle: "Asked in this order. Word-synced lyrics always win."
            )

            GlassCard(padding: 0) {
                VStack(spacing: 0) {
                    ForEach(Array(settings.providerOrder.enumerated()), id: \.element.id) { index, id in
                        providerRow(id)
                        if index < settings.providerOrder.count - 1 {
                            Divider()
                                .padding(.leading, 14)
                        }
                    }
                }
            }

            Text("Only the song title, artist and duration are sent to these services. No account, device ID or analytics data is sent. At least one source stays on.")
                .font(.footnote)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private func providerRow(_ id: LyricsProviderID) -> some View {
        let enabled = settings.isEnabled(id)
        let isLastEnabled = enabled && settings.enabledProviderIDs.count <= 1

        return VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .top, spacing: 10) {
                Toggle(
                    "",
                    isOn: Binding(
                        get: { settings.isEnabled(id) },
                        set: { newValue in
                            Haptics.selection()
                            settings.setEnabled(newValue, for: id)
                        }
                    )
                )
                .labelsHidden()
                .tint(Theme.accent)
                .disabled(isLastEnabled)
                .accessibilityLabel("Use \(id.displayName)")
                .accessibilityValue(enabled ? "On" : "Off")

                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(id.displayName)
                            .font(Theme.rounded(.headline, weight: .semibold))
                            .foregroundStyle(enabled ? Color.primary : Color.secondary)
                        Text(id.qualityBadge)
                            .font(.caption2.weight(.bold))
                            .foregroundStyle(Theme.accent)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 3)
                            .background(Theme.accent.opacity(0.12), in: Capsule())
                    }

                    Text(id.summary)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.leading)
                        .fixedSize(horizontal: false, vertical: true)
                }

                Spacer(minLength: 4)

                VStack(spacing: 4) {
                    Button {
                        Haptics.selection()
                        settings.moveProvider(id, by: -1)
                    } label: {
                        Image(systemName: "arrow.up")
                            .font(.system(size: 13, weight: .bold))
                            .frame(width: 32, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!settings.canMoveProvider(id, by: -1))
                    .opacity(settings.canMoveProvider(id, by: -1) ? 1 : 0.3)
                    .accessibilityLabel("Move \(id.displayName) up")

                    Button {
                        Haptics.selection()
                        settings.moveProvider(id, by: 1)
                    } label: {
                        Image(systemName: "arrow.down")
                            .font(.system(size: 13, weight: .bold))
                            .frame(width: 32, height: 28)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .disabled(!settings.canMoveProvider(id, by: 1))
                    .opacity(settings.canMoveProvider(id, by: 1) ? 1 : 0.3)
                    .accessibilityLabel("Move \(id.displayName) down")
                }
            }

            if isLastEnabled {
                Text("Keep at least one source on.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .padding(.leading, 52)
            }
        }
        .padding(14)
    }

    // MARK: - Credits and privacy

    private var creditsSection: some View {
        GlassCard(padding: 0) {
            NavigationLink {
                LyricsCreditsView(currentLyrics: currentLyrics)
            } label: {
                SettingsLinkRow(
                    icon: "text.book.closed",
                    title: "Lyrics credits",
                    subtitle: "Sources, licenses and community contributors."
                )
                .padding(14)
            }
            .buttonStyle(.plain)
        }
    }

    private var privacyNote: some View {
        Text("Lyrics are saved on this device by artist, title and duration so repeat plays work offline. Auralis is independent and is not affiliated with Spicy Lyrics or Spotify.")
            .font(.footnote)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 4)
    }
}

// MARK: - Delay control

@MainActor
private struct DelayControl: View {
    let title: String
    let subtitle: String
    @Binding var value: Double
    let onReset: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                VStack(alignment: .leading, spacing: 2) {
                    Text(title)
                        .font(Theme.rounded(.subheadline, weight: .semibold))
                    Text(subtitle)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 8)

                Text(String(format: "%+.2f s", value))
                    .font(.system(.subheadline, design: .monospaced).weight(.semibold))
                    .foregroundStyle(abs(value) < 0.005 ? Color.secondary : Theme.accent)
                    .accessibilityLabel("Delay \(String(format: "%+.2f", value)) seconds")

                Button("Reset") {
                    Haptics.soft()
                    onReset()
                }
                .font(.caption.weight(.semibold))
                .foregroundStyle(Theme.accent)
                .buttonStyle(.plain)
                .disabled(abs(value) < 0.005)
                .accessibilityLabel("Reset \(title) delay")
            }

            Slider(
                value: $value,
                in: -LyricsSettingsStore.delayLimit...LyricsSettingsStore.delayLimit,
                step: 0.05
            )
            .tint(Theme.accent)
            .accessibilityLabel("\(title) delay")
            .accessibilityValue("\(String(format: "%+.2f", value)) seconds")
            .accessibilityHint("Adjust from minus five to plus five seconds. Positive values show lyrics later.")

            HStack {
                Text("−5 s")
                Spacer()
                Text("0")
                Spacer()
                Text("+5 s")
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .accessibilityHidden(true)
        }
    }
}

// MARK: - Link row

private struct SettingsLinkRow: View {
    let icon: String
    let title: String
    let subtitle: String

    var body: some View {
        HStack(spacing: 12) {
            Image(systemName: icon)
                .font(.system(size: 17, weight: .semibold))
                .foregroundStyle(Theme.accent)
                .frame(width: 30)

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(Theme.rounded(.headline, weight: .semibold))
                    .foregroundStyle(.primary)
                Text(subtitle)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.leading)
                    .fixedSize(horizontal: false, vertical: true)
            }

            Spacer(minLength: 8)

            Image(systemName: "chevron.right")
                .font(.system(size: 13, weight: .bold))
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 4)
        .contentShape(Rectangle())
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}

#Preview("Settings") {
    PreviewShell { _, _ in
        SettingsView()
    }
}

#Preview("Settings – With Lyrics") {
    PreviewShell { _, _ in
        SettingsView(currentLyrics: PreviewData.lyrics)
    }
}
