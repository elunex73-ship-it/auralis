import SwiftUI

/// Shows the current song and everything still up next. Rows jump to a
/// queued song or remove it; "Clear" empties the rest of the queue.
struct QueueSheet: View {
    @EnvironmentObject private var player: PlayerStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            ZStack {
                AmbientBackground(palette: player.palette)

                if player.currentTrack == nil {
                    ScrollView {
                        EmptyStateView(
                            systemImage: "list.bullet",
                            title: "Nothing queued",
                            message: "Play a song, album, or playlist and the queue will show up here."
                        )
                        .padding(.top, 40)
                        .padding(.horizontal, Theme.pagePadding)
                    }
                } else {
                    ScrollView {
                        LazyVStack(alignment: .leading, spacing: 22) {
                            nowPlayingSection
                                .padding(.horizontal, Theme.pagePadding)

                            upNextSection
                        }
                        .padding(.top, 8)
                        .padding(.bottom, 32)
                    }
                }
            }
            .navigationTitle("Queue")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .presentationDetents([.medium, .large])
        .presentationDragIndicator(.visible)
    }

    // MARK: - Current

    @ViewBuilder
    private var nowPlayingSection: some View {
        if let track = player.currentTrack {
            VStack(alignment: .leading, spacing: 10) {
                Text("Now playing")
                    .font(Theme.rounded(.headline, weight: .bold))
                    .accessibilityAddTraits(.isHeader)

                GlassCard(padding: 12, tint: Theme.accent.opacity(0.35)) {
                    HStack(spacing: 12) {
                        ArtworkView(urls: track.artworkURLs, cornerRadius: 14, symbol: "music.note")
                            .frame(width: 54, height: 54)
                            .overlay {
                                RoundedRectangle(cornerRadius: 14, style: .continuous)
                                    .fill(Color.black.opacity(0.30))
                                Image(systemName: player.isPlaying ? "waveform" : "play.fill")
                                    .font(.system(size: 17, weight: .bold))
                                    .foregroundStyle(.white)
                            }
                            .accessibilityHidden(true)

                        VStack(alignment: .leading, spacing: 3) {
                            Text(track.displayTitle)
                                .font(Theme.rounded(.body, weight: .semibold))
                                .foregroundStyle(Theme.accent)
                                .lineLimit(2)
                            Text(track.artistName)
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }

                        Spacer(minLength: 4)

                        Text(TimeFormat.string(from: track.duration))
                            .font(.caption.monospacedDigit())
                            .foregroundStyle(.secondary)
                            .accessibilityHidden(true)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityLabel("Now playing: \(track.displayTitle), by \(track.artistName)")
                }
            }
        }
    }

    // MARK: - Up next

    private var upNextSection: some View {
        let isEmpty = player.upNext.isEmpty
        let clearAction: (() -> Void)? = isEmpty ? nil : { clearUpNext() }
        return VStack(alignment: .leading, spacing: 12) {
            SectionHeader(
                title: "Up next",
                subtitle: isEmpty ? nil : "From \(player.contextTitle)",
                actionTitle: isEmpty ? nil : "Clear",
                action: clearAction
            )
            .padding(.horizontal, Theme.pagePadding)

            if player.upNext.isEmpty {
                EmptyStateView(
                    systemImage: "plus.circle",
                    title: "Nothing up next",
                    message: "Use a song's more options menu to choose Play Next or Add to Queue."
                )
                .padding(.horizontal, Theme.pagePadding)
            } else {
                let indices = player.upNextQueueIndices
                let tracks = player.upNext
                GlassCard(padding: 8) {
                    LazyVStack(spacing: 0) {
                        ForEach(Array(indices.enumerated()), id: \.element) { offset, queueIndex in
                            if offset < tracks.count {
                                let track = tracks[offset]
                                upNextRow(track: track, queueIndex: queueIndex, position: offset + 1, total: tracks.count)
                                if offset < tracks.count - 1 {
                                    Divider()
                                        .padding(.leading, 60)
                                }
                            }
                        }
                    }
                }
                .padding(.horizontal, Theme.pagePadding)
            }
        }
    }

    private func clearUpNext() {
        Haptics.soft()
        player.clearUpNext()
    }

    private func upNextRow(track: Track, queueIndex: Int, position: Int, total: Int) -> some View {
        HStack(spacing: 8) {
            Button {
                Haptics.tap()
                player.jumpToQueueItem(queueIndex)
            } label: {
                HStack(spacing: 12) {
                    ArtworkView(urls: track.artworkURLs, cornerRadius: 12, symbol: "music.note")
                        .frame(width: 46, height: 46)

                    VStack(alignment: .leading, spacing: 2) {
                        Text(track.displayTitle)
                            .font(Theme.rounded(.subheadline, weight: .semibold))
                            .foregroundStyle(.primary)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                        Text(track.artistName)
                            .font(.caption)
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)

                    Text(TimeFormat.string(from: track.duration))
                        .font(.caption.monospacedDigit())
                        .foregroundStyle(.secondary)
                        .dynamicTypeSize(...DynamicTypeSize.xxLarge)
                }
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(track.displayTitle), by \(track.artistName), position \(position) of \(total)")
            .accessibilityHint("Double tap to play this song now.")

            Button {
                Haptics.soft()
                player.removeFromQueue(atQueueIndex: queueIndex)
            } label: {
                Image(systemName: "minus.circle")
                    .font(.system(size: 20, weight: .regular))
                    .foregroundStyle(.secondary)
                    .frame(width: 36, height: 44)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .accessibilityLabel("Remove \(track.displayTitle) from queue")
        }
        .padding(.vertical, 4)
    }
}

#Preview("Queue") {
    PreviewShell { _, _ in
        QueueSheet()
    }
}
