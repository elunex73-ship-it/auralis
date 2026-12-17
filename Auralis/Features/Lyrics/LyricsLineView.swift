import Foundation
import SwiftUI

enum LyricsLineDisplayState: Equatable {
    case past
    case current
    case upcoming
}

/// One lyric line. Full style fills words (or syllables) as they are sung;
/// Simple and Minimal use a line-level highlight. Background vocals are shown
/// smaller and fade in when the line becomes current. Tapping a timed line
/// seeks to it. Reduce Motion switches word fill to a line-level highlight and
/// removes spring/scale motion.
struct LyricsLineView: View {
    let line: LyricsLine
    let state: LyricsLineDisplayState
    let currentTime: TimeInterval?
    let style: LyricsStyle
    let reduceMotion: Bool
    let onTap: (() -> Void)?

    var body: some View {
        Group {
            if let onTap, line.hasLineTiming {
                Button(action: onTap) {
                    content
                }
                .buttonStyle(.plain)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(accessibilityText)
                .accessibilityValue(accessibilityValue)
                .accessibilityHint("Double tap to jump to this line.")
                .accessibilityAddTraits(state == .current ? [.isSelected] : [])
            } else {
                content
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(accessibilityText)
                    .accessibilityValue(accessibilityValue)
            }
        }
        .frame(maxWidth: .infinity)
        .animation(reduceMotion ? nil : Theme.spring, value: state)
    }

    // MARK: - Content

    private var content: some View {
        VStack(spacing: 6) {
            mainLine

            ForEach(line.backgroundLines) { background in
                LyricsBackgroundLineView(
                    text: background.text,
                    opacity: backgroundOpacity(for: background)
                )
            }
        }
        .padding(.vertical, style == .minimal ? 10 : 4)
        .frame(maxWidth: .infinity)
        .contentShape(Rectangle())
    }

    @ViewBuilder
    private var mainLine: some View {
        if style == .full,
           !reduceMotion,
           let currentTime,
           line.hasWordTiming {
            CenteredFlowLayout(spacing: 6, lineSpacing: 4) {
                ForEach(line.words.filter { $0.hasTiming }) { word in
                    KaraokeWordView(
                        word: word,
                        currentTime: currentTime,
                        font: mainFont
                    )
                }
            }
            .frame(maxWidth: .infinity)
        } else {
            Text(line.text)
                .font(mainFont)
                .foregroundStyle(mainColor)
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
                .shadow(color: glowColor, radius: state == .current ? 10 : 0)
        }
    }

    // MARK: - Styling

    private var mainFont: Font {
        switch style {
        case .full:
            return state == .current
                ? Theme.rounded(.title2, weight: .bold)
                : Theme.rounded(.title3, weight: .semibold)
        case .simple:
            return state == .current
                ? Theme.rounded(.title3, weight: .bold)
                : Theme.rounded(.body, weight: .medium)
        case .minimal:
            return Theme.rounded(.title2, weight: .bold)
        }
    }

    private var mainColor: Color {
        switch state {
        case .past:
            return Color.primary.opacity(0.30)
        case .upcoming:
            return Color.primary.opacity(0.55)
        case .current:
            return Color.primary
        }
    }

    private var glowColor: Color {
        state == .current ? Theme.accent.opacity(0.45) : .clear
    }

    private func backgroundOpacity(for background: LyricsLine) -> Double {
        if state == .current, let currentTime {
            let fadeStart = background.startTime - 0.15
            let progress = (currentTime - fadeStart) / 0.35
            return min(1, max(0, progress))
        }
        switch state {
        case .past:
            return 0.5
        case .upcoming:
            return 0.42
        case .current:
            return 0.85
        }
    }

    private var accessibilityText: String {
        guard !line.backgroundLines.isEmpty else { return line.text }
        let backgrounds = line.backgroundLines.map(\.text).joined(separator: ", ")
        return "\(line.text). Background vocals: \(backgrounds)"
    }

    private var accessibilityValue: String {
        switch state {
        case .current:
            return "Current line"
        case .past:
            return "Past line"
        case .upcoming:
            return line.hasLineTiming ? "Upcoming line" : "Not timed"
        }
    }
}

// MARK: - Background vocals

private struct LyricsBackgroundLineView: View {
    let text: String
    let opacity: Double

    var body: some View {
        Text(text)
            .font(Theme.rounded(.footnote, weight: .semibold))
            .foregroundStyle(Theme.accent.opacity(0.92))
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, 10)
            .opacity(opacity)
            .accessibilityHidden(true)
    }
}

// MARK: - Word / syllable karaoke

private struct KaraokeWordView: View {
    let word: LyricsWord
    let currentTime: TimeInterval
    let font: Font

    var body: some View {
        if let syllables = word.syllables, syllables.count > 1 {
            HStack(spacing: 0) {
                ForEach(syllables) { syllable in
                    KaraokeSegmentView(
                        text: syllable.text,
                        startTime: syllable.startTime,
                        endTime: syllable.endTime,
                        currentTime: currentTime,
                        font: font
                    )
                }
            }
        } else {
            KaraokeSegmentView(
                text: word.text,
                startTime: word.startTime,
                endTime: word.endTime,
                currentTime: currentTime,
                font: font
            )
        }
    }
}

private struct KaraokeSegmentView: View {
    let text: String
    let startTime: TimeInterval
    let endTime: TimeInterval
    let currentTime: TimeInterval
    let font: Font

    private var progress: CGFloat {
        let duration = max(0.05, endTime - startTime)
        let raw = (currentTime - startTime) / duration
        return CGFloat(min(1, max(0, raw)))
    }

    var body: some View {
        Text(text)
            .font(font)
            .foregroundStyle(Color.primary.opacity(0.34))
            .overlay {
                GeometryReader { proxy in
                    Text(text)
                        .font(font)
                        .foregroundStyle(
                            LinearGradient(
                                colors: [Theme.accent, Theme.accentSecondary],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: proxy.size.width, alignment: .leading)
                        .mask(alignment: .leading) {
                            Rectangle()
                                .frame(width: proxy.size.width * progress)
                        }
                }
            }
            .shadow(color: progress > 0 ? Theme.accent.opacity(0.45) : .clear, radius: 8)
    }
}

// MARK: - Centered flow layout

/// Lays words out left to right, wraps at the available width, and centers
/// each row. Works with Dynamic Type because every word is measured at its
/// natural size.
private struct CenteredFlowLayout: Layout {
    var spacing: CGFloat = 6
    var lineSpacing: CGFloat = 4

    private struct Row {
        var indices: [Int]
        var width: CGFloat
        var height: CGFloat
    }

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let limit = proposal.width ?? .infinity
        let computed = rows(for: subviews, maxWidth: limit)
        let height = computed.reduce(0) { $0 + $1.height }
            + CGFloat(max(0, computed.count - 1)) * lineSpacing
        let width = computed.map(\.width).max() ?? 0
        return CGSize(width: proposal.width ?? width, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        let computed = rows(for: subviews, maxWidth: bounds.width)
        var y = bounds.minY
        for row in computed {
            var x = bounds.minX + (bounds.width - row.width) / 2
            for index in row.indices {
                let size = subviews[index].sizeThatFits(.unspecified)
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                    anchor: .topLeading,
                    proposal: ProposedViewSize(width: size.width, height: size.height)
                )
                x += size.width + spacing
            }
            y += row.height + lineSpacing
        }
    }

    private func rows(for subviews: Subviews, maxWidth: CGFloat) -> [Row] {
        var result: [Row] = []
        var currentIndices: [Int] = []
        var currentWidth: CGFloat = 0
        var currentHeight: CGFloat = 0
        let limit = maxWidth.isFinite ? maxWidth : .greatestFiniteMagnitude

        for index in subviews.indices {
            let size = subviews[index].sizeThatFits(.unspecified)
            let additional = currentIndices.isEmpty ? size.width : spacing + size.width
            if !currentIndices.isEmpty, currentWidth + additional > limit {
                result.append(Row(indices: currentIndices, width: currentWidth, height: currentHeight))
                currentIndices = [index]
                currentWidth = size.width
                currentHeight = size.height
            } else {
                currentIndices.append(index)
                currentWidth += additional
                currentHeight = max(currentHeight, size.height)
            }
        }
        if !currentIndices.isEmpty {
            result.append(Row(indices: currentIndices, width: currentWidth, height: currentHeight))
        }
        return result
    }
}

#Preview("Lyric Lines") {
    ZStack {
        LinearGradient(
            colors: [Color(hex: 0x1A102E), Color(hex: 0x7A1F45)],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
        .ignoresSafeArea()

        VStack(spacing: 18) {
            LyricsLineView(
                line: PreviewData.lyrics.lines[0],
                state: .past,
                currentTime: nil,
                style: .full,
                reduceMotion: false,
                onTap: {}
            )
            LyricsLineView(
                line: PreviewData.lyrics.lines[1],
                state: .current,
                currentTime: 3.4,
                style: .full,
                reduceMotion: false,
                onTap: {}
            )
            LyricsLineView(
                line: PreviewData.lyrics.lines[2],
                state: .upcoming,
                currentTime: nil,
                style: .full,
                reduceMotion: false,
                onTap: {}
            )
        }
        .padding(24)
    }
}
