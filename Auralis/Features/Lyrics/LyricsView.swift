import Foundation
import SwiftUI
import UIKit

/// Full-screen synced lyrics, opened from Now Playing. The top control bar is
/// glass; the background is the animated album-art gradient. The stage owns
/// the display-link clock so only the lyric list updates each frame.
@MainActor
struct LyricsView: View {
    @EnvironmentObject private var player: PlayerStore
    @EnvironmentObject private var settings: LyricsSettingsStore
    @Environment(\.dismiss) private var dismiss

    @StateObject private var controller: LyricsController
    @State private var showSettings = false
    private let previewState: LyricsController.State?

    init(previewState: LyricsController.State? = nil) {
        self.previewState = previewState
        _controller = StateObject(wrappedValue: LyricsController(initialState: previewState ?? .idle))
    }

    var body: some View {
        ZStack {
            NowPlayingBackground(palette: player.palette)

            VStack(spacing: 0) {
                topBar
                content
            }
        }
        .sheet(isPresented: $showSettings) {
            SettingsView(currentLyrics: controller.loadedLyrics)
        }
        .onAppear { loadCurrent() }
        .onChange(of: player.currentTrack?.id) { _, _ in loadCurrent() }
        .onDisappear { controller.cancel() }
    }

    // MARK: - Top glass control bar

    private var topBar: some View {
        HStack(spacing: 8) {
            Button {
                Haptics.tap()
                dismiss()
            } label: {
                Image(systemName: "chevron.down")
                    .font(.system(size: 17, weight: .bold))
                    .foregroundStyle(.primary)
                    .frame(width: 42, height: 42)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
            .accessibilityLabel("Close lyrics")

            VStack(alignment: .leading, spacing: 1) {
                Text("LYRICS")
                    .font(.caption2.weight(.bold))
                    .tracking(1.2)
                    .foregroundStyle(.secondary)
                Text(player.currentTrack?.displayTitle ?? "Lyrics")
                    .font(Theme.rounded(.footnote, weight: .semibold))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .combine)
            .accessibilityLabel("Lyrics for \(player.currentTrack?.displayTitle ?? "current song")")

            Menu {
                ForEach(LyricsStyle.allCases) { style in
                    Button {
                        Haptics.selection()
                        settings.style = style
                    } label: {
                        if settings.style == style {
                            Label(style.title, systemImage: "checkmark")
                        } else {
                            Label(style.title, systemImage: style.symbolName)
                        }
                    }
                }
            } label: {
                Image(systemName: "textformat.size")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 42, height: 42)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
            .accessibilityLabel("Lyric style")
            .accessibilityValue(settings.style.title)
            .accessibilityHint("Choose Full, Simple, or Minimal.")

            Button {
                Haptics.tap()
                showSettings = true
            } label: {
                Image(systemName: "gearshape")
                    .font(.system(size: 17, weight: .semibold))
                    .foregroundStyle(.primary)
                    .frame(width: 42, height: 42)
                    .contentShape(Circle())
            }
            .buttonStyle(PressableButtonStyle(pressedScale: 0.92))
            .accessibilityLabel("Lyrics settings")
            .accessibilityHint("Opens lyric style, timing, calibration and source order.")
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
        .glassSurface(cornerRadius: 28)
        .padding(.horizontal, 16)
        .padding(.top, 8)
        .padding(.bottom, 6)
    }

    // MARK: - State content

    @ViewBuilder
    private var content: some View {
        switch controller.state {
        case .idle, .loading:
            loadingView
        case .loaded(let lyrics, let isFromCache):
            if let track = player.currentTrack {
                LyricsStage(
                    lyrics: lyrics,
                    track: track,
                    isFromCache: isFromCache,
                    style: settings.style,
                    effectiveDelay: settings.effectiveDelay(for: track.id)
                )
                .id(lyrics.id)
            } else {
                loadingView
            }
        case .instrumental(let lyrics, let isFromCache):
            instrumentalView(lyrics: lyrics, isFromCache: isFromCache)
        case .notFound:
            notFoundView
        case .unavailable(let message, let isOffline, let retryAfter):
            unavailableView(message: message, isOffline: isOffline, retryAfter: retryAfter)
        }
    }

    private var loadingView: some View {
        VStack(spacing: 16) {
            ProgressView()
                .controlSize(.large)
                .tint(Theme.accent)
            Text("Finding lyrics…")
                .font(Theme.rounded(.title3, weight: .bold))
            if let track = player.currentTrack {
                Text("\(track.displayTitle) · \(track.artistName)")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(2)
            }
        }
        .padding(24)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .accessibilityElement(children: .combine)
        .accessibilityLabel("Finding lyrics for \(player.currentTrack?.displayTitle ?? "this song")")
    }

    private func instrumentalView(lyrics: Lyrics, isFromCache: Bool) -> some View {
        ScrollView {
            VStack(spacing: 16) {
                EmptyStateView(
                    systemImage: "waveform",
                    title: "Instrumental track",
                    message: "This song has no lyrics. Enjoy the music."
                )
                LyricsAttributionFooter(lyrics: lyrics, isFromCache: isFromCache, effectiveDelay: 0)
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var notFoundView: some View {
        ScrollView {
            VStack(spacing: 12) {
                EmptyStateView(
                    systemImage: "text.magnifyingglass",
                    title: "No lyrics found",
                    message: "No lyric source had lyrics for this song. Try again, or change the source order in Lyrics Settings.",
                    actionTitle: "Try again",
                    action: retry
                )
                Button("Lyrics settings") {
                    Haptics.tap()
                    showSettings = true
                }
                .glassButtonStyle()
            }
            .padding(.horizontal, 20)
            .padding(.top, 24)
            .padding(.bottom, 32)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func unavailableView(message: String, isOffline: Bool, retryAfter: Date?) -> some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let remaining: Int = {
                guard let retryAfter else { return 0 }
                return max(0, Int(retryAfter.timeIntervalSince(context.date).rounded(.up)))
            }()
            let canRetry = remaining == 0

            ScrollView {
                VStack(spacing: 12) {
                    EmptyStateView(
                        systemImage: isOffline ? "wifi.slash" : "exclamationmark.triangle",
                        title: isOffline ? "You're offline" : "Lyrics unavailable",
                        message: message,
                        actionTitle: canRetry ? "Try again" : nil,
                        action: canRetry ? { retry() } : nil
                    )

                    if !canRetry {
                        Text("You can try again in \(remaining) seconds.")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(.secondary)
                            .accessibilityLabel("You can try again in \(remaining) seconds.")
                    }

                    Button("Lyrics settings") {
                        Haptics.tap()
                        showSettings = true
                    }
                    .glassButtonStyle()
                }
                .padding(.horizontal, 20)
                .padding(.top, 24)
                .padding(.bottom, 32)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }

    // MARK: - Actions

    private func loadCurrent() {
        guard previewState == nil, let track = player.currentTrack else { return }
        controller.load(track: track, providerIDs: settings.enabledProviderIDs)
    }

    private func retry() {
        guard let track = player.currentTrack else { return }
        Haptics.tap()
        controller.retry(track: track, providerIDs: settings.enabledProviderIDs)
    }
}

// MARK: - Stage

/// The scrolling lyric list. It owns the display-link clock and re-anchors it
/// to the player on pause, resume, seek and track changes. The current line
/// is announced to VoiceOver when it changes.
@MainActor
private struct LyricsStage: View {
    let lyrics: Lyrics
    let track: Track
    let isFromCache: Bool
    let style: LyricsStyle
    let effectiveDelay: TimeInterval

    @EnvironmentObject private var player: PlayerStore
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @StateObject private var clock = LyricsPlaybackClock()
    @State private var lastAnnouncedLineID: UUID?

    private struct VisibleLine: Identifiable {
        let line: LyricsLine
        let state: LyricsLineDisplayState
        var id: UUID { line.id }
    }

    private var adjustedTime: TimeInterval {
        clock.time - effectiveDelay
    }

    private var activeIndex: Int? {
        lyrics.activeLineIndex(at: adjustedTime)
    }

    private var visibleLines: [VisibleLine] {
        guard lyrics.hasRealTiming else {
            return lyrics.lines.map { VisibleLine(line: $0, state: .upcoming) }
        }

        let active = activeIndex
        switch style {
        case .minimal:
            let index = active ?? 0
            guard lyrics.lines.indices.contains(index) else { return [] }
            return [
                VisibleLine(
                    line: lyrics.lines[index],
                    state: active == nil ? .upcoming : .current
                )
            ]
        case .full, .simple:
            return lyrics.lines.enumerated().map { index, line in
                let state: LyricsLineDisplayState
                if let active {
                    if index < active {
                        state = .past
                    } else if index == active {
                        state = .current
                    } else {
                        state = .upcoming
                    }
                } else {
                    state = .upcoming
                }
                return VisibleLine(line: line, state: state)
            }
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical, showsIndicators: false) {
                LazyVStack(spacing: style == .minimal ? 18 : 14) {
                    if !lyrics.hasRealTiming {
                        timingNotice
                    }

                    ForEach(visibleLines) { item in
                        LyricsLineView(
                            line: item.line,
                            state: item.state,
                            currentTime: item.state == .current ? adjustedTime : nil,
                            style: style,
                            reduceMotion: reduceMotion,
                            onTap: item.line.hasLineTiming ? { seek(to: item.line) } : nil
                        )
                        .id(item.line.id)
                    }

                    LyricsAttributionFooter(
                        lyrics: lyrics,
                        isFromCache: isFromCache,
                        effectiveDelay: effectiveDelay
                    )
                    .padding(.top, 18)
                }
                .padding(.horizontal, 24)
                .padding(.top, 12)
                .padding(.bottom, 44)
            }
            .onAppear {
                syncClock()
                scrollToActive(proxy: proxy, animated: false)
                announceActiveLine()
            }
            .onChange(of: activeIndex) { _, _ in
                scrollToActive(proxy: proxy, animated: !reduceMotion)
                announceActiveLine()
            }
            .onChange(of: style) { _, _ in
                scrollToActive(proxy: proxy, animated: false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .onAppear { syncClock() }
        .onDisappear { clock.stop() }
        .onChange(of: player.position) { _, _ in syncClock() }
        .onChange(of: player.isPlaying) { _, _ in syncClock() }
        .onChange(of: player.seekRevision) { _, _ in syncClock() }
        .onChange(of: player.currentTrack?.id) { _, _ in syncClock() }
    }

    private var timingNotice: some View {
        Label(
            "Timing is not available for this song. Lyrics are shown without sync.",
            systemImage: "clock.badge.questionmark"
        )
        .font(.footnote.weight(.semibold))
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .glassSurface(cornerRadius: 18)
        .frame(maxWidth: .infinity)
        .accessibilityElement(children: .combine)
    }

    // MARK: - Clock and scrolling

    private func syncClock() {
        clock.sync(
            playerPosition: player.position,
            isPlaying: player.isPlaying,
            seekRevision: player.seekRevision,
            trackID: player.currentTrack?.id
        )
    }

    private func scrollToActive(proxy: ScrollViewProxy, animated: Bool) {
        guard let active = activeIndex, lyrics.lines.indices.contains(active) else { return }
        let id = lyrics.lines[active].id
        if animated {
            withAnimation(reduceMotion ? nil : Theme.spring) {
                proxy.scrollTo(id, anchor: .center)
            }
        } else {
            proxy.scrollTo(id, anchor: .center)
        }
    }

    private func seek(to line: LyricsLine) {
        // Positive delay shows lyrics later, so seek ahead by the delay to
        // make the tapped line current at the new playback position.
        let target = max(0, line.startTime + effectiveDelay)
        Haptics.selection()
        player.seek(to: target)
    }

    private func announceActiveLine() {
        guard UIAccessibility.isVoiceOverRunning,
              let active = activeIndex,
              lyrics.lines.indices.contains(active)
        else { return }
        let line = lyrics.lines[active]
        guard lastAnnouncedLineID != line.id else { return }
        lastAnnouncedLineID = line.id
        let text: String
        if line.backgroundLines.isEmpty {
            text = line.text
        } else {
            let backgrounds = line.backgroundLines.map(\.text).joined(separator: ", ")
            text = "\(line.text). Background vocals: \(backgrounds)"
        }
        UIAccessibility.post(notification: .announcement, argument: text)
    }
}

// MARK: - Attribution footer

private struct LyricsAttributionFooter: View {
    let lyrics: Lyrics
    let isFromCache: Bool
    let effectiveDelay: TimeInterval

    var body: some View {
        VStack(spacing: 6) {
            Text(lyrics.source.creditText)
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)

            if let contributors = lyrics.contributorNames {
                Text("Lyrics by \(contributors)")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            HStack(spacing: 12) {
                Link(destination: lyrics.source.resultURL ?? lyrics.source.providerHomepage) {
                    Label("View source", systemImage: "arrow.up.right.square")
                }
                if let upstreamURL = lyrics.source.upstreamURL {
                    Link(destination: upstreamURL) {
                        Label(lyrics.source.upstreamName ?? "Upstream", systemImage: "link")
                    }
                }
            }
            .font(.caption.weight(.semibold))
            .tint(Theme.accent)

            HStack(spacing: 8) {
                Text(lyrics.syncQuality.label)
                if abs(effectiveDelay) >= 0.005 {
                    Text("·")
                    Text("Offset \(String(format: "%+.2f", effectiveDelay)) s")
                }
                if isFromCache {
                    Text("·")
                    Label("Saved for offline", systemImage: "arrow.down.circle")
                }
            }
            .font(.caption2)
            .foregroundStyle(.secondary)
            .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.top, 8)
        .accessibilityElement(children: .combine)
    }
}

#Preview("Lyrics") {
    PreviewShell { _, _ in
        LyricsView(previewState: .loaded(PreviewData.lyrics, isFromCache: false))
    }
}

#Preview("Lyrics – Instrumental") {
    PreviewShell { _, _ in
        LyricsView(previewState: .instrumental(PreviewData.instrumentalLyrics, isFromCache: true))
    }
}

#Preview("Lyrics – Not Found") {
    PreviewShell { _, _ in
        LyricsView(previewState: .notFound)
    }
}

#Preview("Lyrics – Offline") {
    PreviewShell { _, _ in
        LyricsView(
            previewState: .unavailable(
                message: "You are offline. Connect to the internet to find lyrics for this song.",
                isOffline: true,
                retryAfter: nil
            )
        )
    }
}
