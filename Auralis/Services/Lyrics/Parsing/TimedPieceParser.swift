import Foundation

/// Parses the word-timed lyric shapes used by NetEase (YRC) and KuGou (KRC).
///
/// YRC writes every word with a time from the start of the track:
/// `[43060,3600](43060,120,0)To (43180,330,0)seize ...`
/// KRC writes every word with a time from the start of its line:
/// `[0,4690]<0,1340,0>Blinding<1340,167,0> <1507,1005,0>Lights ...`
/// In both, the text for a piece runs from the end of its tag to the start of
/// the next tag. Empty pieces (spaces) are skipped.
enum TimedPieceParser {
    private static let headerRegex = try? NSRegularExpression(pattern: "^\\[(\\d+),(\\d+)\\]")
    private static let yrcPieceRegex = try? NSRegularExpression(pattern: "\\((\\d+),(\\d+),-?\\d+\\)")
    private static let krcPieceRegex = try? NSRegularExpression(pattern: "<(\\d+),(\\d+),-?\\d+>")

    static func parse(_ body: String, krc: Bool) -> [LyricsLine] {
        let pieceRegex = krc ? krcPieceRegex : yrcPieceRegex
        guard let headerRegex, let pieceRegex else { return [] }

        var lines: [LyricsLine] = []
        for row in body.components(separatedBy: .newlines) {
            guard !row.isEmpty else { continue }
            let fullRange = NSRange(row.startIndex..., in: row)
            guard let header = headerRegex.firstMatch(in: row, options: [], range: fullRange),
                  let lineStartRange = Range(header.range(at: 1), in: row),
                  let lineDurationRange = Range(header.range(at: 2), in: row),
                  let lineStartMs = Int(row[lineStartRange]),
                  let lineDurationMs = Int(row[lineDurationRange])
            else { continue }

            var pieces: [NSTextCheckingResult] = []
            let searchStart = header.range.location + header.range.length
            if searchStart < fullRange.length {
                let tail = NSRange(location: searchStart, length: fullRange.length - searchStart)
                pieces = pieceRegex.matches(in: row, options: [], range: tail)
            }
            guard !pieces.isEmpty else { continue }

            var words: [LyricsWord] = []
            for (index, piece) in pieces.enumerated() {
                guard let startRange = Range(piece.range(at: 1), in: row),
                      let durationRange = Range(piece.range(at: 2), in: row),
                      let offsetMs = Int(row[startRange]),
                      let durationMs = Int(row[durationRange])
                else { continue }

                let textStart = piece.range.location + piece.range.length
                let textEnd = index + 1 < pieces.count ? pieces[index + 1].range.location : fullRange.length
                guard textEnd > textStart else { continue }
                let raw = (row as NSString).substring(with: NSRange(location: textStart, length: textEnd - textStart))
                let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !text.isEmpty else { continue }

                let startMs = offsetMs + (krc ? lineStartMs : 0)
                let endMs = startMs + max(durationMs, 1)
                let start = Double(startMs) / 1000
                let end = Double(endMs) / 1000
                guard start.isFinite, end.isFinite, start >= 0 else { continue }
                words.append(
                    LyricsWord(
                        text: text,
                        startTime: start,
                        endTime: max(end, start + 0.01)
                    )
                )
            }
            guard !words.isEmpty else { continue }

            let lineStart = Double(lineStartMs) / 1000
            let headerEnd = lineStart + Double(lineDurationMs) / 1000
            let lineEnd = max(headerEnd, words.last?.endTime ?? lineStart)
            lines.append(
                LyricsLine(
                    text: words.map(\.text).joined(separator: " "),
                    startTime: lineStart,
                    endTime: max(lineEnd, lineStart + 0.05),
                    words: words
                )
            )
        }

        return lines.sorted { $0.startTime < $1.startTime }
    }
}
