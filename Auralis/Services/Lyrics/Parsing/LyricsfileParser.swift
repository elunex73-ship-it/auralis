import Foundation

/// Minimal, safe parser for the Lyricsfile 1.0 YAML subset that LRCLIB
/// returns. It reads only the fields Auralis needs: version, metadata
/// (instrumental/language) and timed lines with optional timed words. It never
/// loads arbitrary YAML tags, aliases, or the plain block.
enum LyricsfileParser {
    struct Result: Sendable {
        let lines: [LyricsLine]
        let isInstrumental: Bool
        let language: String?
        let title: String?
        let artist: String?
        let album: String?
    }

    private struct RawWord {
        var text = ""
        var startMs: Int?
        var endMs: Int?
    }

    private struct RawLine {
        var text = ""
        var startMs: Int?
        var endMs: Int?
        var words: [RawWord] = []
    }

    private enum Block {
        case none
        case metadata
        case lines
        case plain
    }

    static func parse(_ yaml: String, duration: TimeInterval = 0) -> Result? {
        var block: Block = .none
        var inWords = false
        var lineIndent = 0
        var plainIndent = 0

        var version: String?
        var title: String?
        var artist: String?
        var album: String?
        var language: String?
        var instrumental = false
        var rawLines: [RawLine] = []

        for rawLine in yaml.components(separatedBy: .newlines) {
            let trimmed = rawLine.trimmingCharacters(in: .whitespaces)
            if trimmed.isEmpty { continue }
            let indent = leadingSpaceCount(rawLine)

            if block == .plain {
                if indent > plainIndent { continue }
                block = .none
            }
            if trimmed.hasPrefix("#") { continue }

            let isSequenceItem = trimmed.hasPrefix("- ") || trimmed == "-"
            let topLevel = indent == 0 && !isSequenceItem ? splitKeyValue(trimmed) : nil
            if let topLevel, ["version", "metadata", "lines", "plain"].contains(topLevel.key) {
                inWords = false
                switch topLevel.key {
                case "version":
                    version = parseScalar(topLevel.value)
                case "metadata":
                    block = .metadata
                case "lines":
                    rawLines = []
                    block = .lines
                    lineIndent = -1
                case "plain":
                    block = .plain
                    plainIndent = indent
                default:
                    block = .none
                }
                continue
            }

            switch block {
            case .metadata:
                guard let pair = splitKeyValue(trimmed) else { continue }
                let value = parseScalar(pair.value)
                switch pair.key {
                case "title": title = value
                case "artist": artist = value
                case "album": album = value
                case "language": language = value.isEmpty ? nil : value
                case "instrumental":
                    instrumental = value.lowercased() == "true"
                default:
                    break
                }

            case .lines:
                if isSequenceItem {
                    let rest = String(trimmed.dropFirst(2)).trimmingCharacters(in: .whitespaces)
                    guard !rest.isEmpty, let item = splitKeyValue(rest) else { continue }
                    if inWords && indent > lineIndent {
                        appendWordField(item.key, item.value, to: &rawLines)
                    } else {
                        rawLines.append(RawLine())
                        lineIndent = indent
                        inWords = false
                        applyLineField(item.key, item.value, to: &rawLines)
                    }
                    continue
                }

                guard let pair = splitKeyValue(trimmed) else { continue }

                if inWords {
                    appendWordField(pair.key, pair.value, to: &rawLines)
                } else if pair.key == "words" {
                    let rawValue = pair.value.trimmingCharacters(in: .whitespaces)
                    inWords = rawValue.isEmpty
                    if rawValue == "[]" { inWords = false }
                } else {
                    applyLineField(pair.key, pair.value, to: &rawLines)
                }

            case .plain:
                break

            case .none:
                // Inline flow sequence for `lines: []` is ignored. If the value
                // was a list, there are no timed lines to read.
                break
            }
        }

        guard version == "1.0" else { return nil }

        let base = Result(
            lines: [],
            isInstrumental: instrumental,
            language: language,
            title: title,
            artist: artist,
            album: album
        )
        if instrumental { return base }

        var built: [LyricsLine] = []
        for (index, item) in rawLines.enumerated() {
            guard let startMs = item.startMs, startMs >= 0 else { continue }
            let start = Double(startMs) / 1000

            var words: [LyricsWord] = []
            for (wordIndex, rawWord) in item.words.enumerated() {
                guard let wordStartMs = rawWord.startMs, wordStartMs >= 0 else { continue }
                let wordText = rawWord.text.trimmingCharacters(in: .whitespacesAndNewlines)
                guard !wordText.isEmpty else { continue }
                let wordStart = Double(wordStartMs) / 1000

                var wordEnd: TimeInterval?
                if let explicitEnd = rawWord.endMs, Double(explicitEnd) / 1000 > wordStart {
                    wordEnd = Double(explicitEnd) / 1000
                }
                if wordEnd == nil, wordIndex + 1 < item.words.count {
                    let nextStart = item.words[(wordIndex + 1)...]
                        .compactMap(\.startMs)
                        .first(where: { $0 > wordStartMs })
                    if let nextStart {
                        wordEnd = Double(nextStart) / 1000
                    }
                }
                if wordEnd == nil, let lineEndMs = item.endMs, Double(lineEndMs) / 1000 > wordStart {
                    wordEnd = Double(lineEndMs) / 1000
                }

                let end = wordEnd ?? (wordStart + 0.35)
                words.append(
                    LyricsWord(
                        text: wordText,
                        startTime: wordStart,
                        endTime: max(end, wordStart + 0.05)
                    )
                )
            }

            var text = item.text.trimmingCharacters(in: .whitespacesAndNewlines)
            if text.isEmpty, !words.isEmpty {
                text = words.map(\.text).joined(separator: " ")
            }
            guard !text.isEmpty else { continue }

            var end: TimeInterval
            if let explicitEnd = item.endMs, Double(explicitEnd) / 1000 > start {
                end = Double(explicitEnd) / 1000
            } else if let nextStart = rawLines[(index + 1)...]
                .compactMap(\.startMs)
                .first(where: { $0 > startMs }) {
                end = Double(nextStart) / 1000
            } else if duration.isFinite, duration > start {
                end = duration
            } else if let lastWordEnd = words.last?.endTime, lastWordEnd > start {
                end = lastWordEnd
            } else {
                end = start + 4
            }
            if let lastWordEnd = words.last?.endTime, lastWordEnd > end {
                end = lastWordEnd
            }

            built.append(
                LyricsLine(
                    text: text,
                    startTime: start,
                    endTime: max(end, start + 0.05),
                    words: words,
                    backgroundLines: [],
                    agent: nil
                )
            )
        }

        built.sort { $0.startTime < $1.startTime }
        return Result(
            lines: built,
            isInstrumental: false,
            language: language,
            title: title,
            artist: artist,
            album: album
        )
    }

    // MARK: - Field helpers

    private static func applyLineField(_ key: String, _ rawValue: String, to rawLines: inout [RawLine]) {
        guard !rawLines.isEmpty else { return }
        let value = parseScalar(rawValue)
        let index = rawLines.count - 1
        switch key {
        case "text":
            rawLines[index].text = value
        case "start_ms":
            rawLines[index].startMs = Int(value)
        case "end_ms":
            rawLines[index].endMs = Int(value)
        default:
            break
        }
    }

    private static func appendWordField(_ key: String, _ rawValue: String, to rawLines: inout [RawLine]) {
        guard !rawLines.isEmpty else { return }
        let value = parseScalar(rawValue)
        let lineIndex = rawLines.count - 1
        if rawLines[lineIndex].words.isEmpty {
            rawLines[lineIndex].words.append(RawWord())
        }
        let wordIndex = rawLines[lineIndex].words.count - 1
        switch key {
        case "text":
            rawLines[lineIndex].words[wordIndex].text = value
        case "start_ms":
            rawLines[lineIndex].words[wordIndex].startMs = Int(value)
        case "end_ms":
            rawLines[lineIndex].words[wordIndex].endMs = Int(value)
        default:
            break
        }
    }

    private static func leadingSpaceCount(_ line: String) -> Int {
        var count = 0
        for character in line {
            if character == " " {
                count += 1
            } else if character == "\t" {
                count += 4
            } else {
                break
            }
        }
        return count
    }

    private static func splitKeyValue(_ trimmed: String) -> (key: String, value: String)? {
        guard let colon = trimmed.firstIndex(of: ":") else { return nil }
        let key = String(trimmed[..<colon]).trimmingCharacters(in: .whitespaces)
        guard !key.isEmpty else { return nil }
        let value = String(trimmed[trimmed.index(after: colon)...]).trimmingCharacters(in: .whitespaces)
        return (key, value)
    }

    /// Reads a single-line YAML scalar: single-quoted, double-quoted, or plain.
    private static func parseScalar(_ raw: String) -> String {
        let value = raw.trimmingCharacters(in: .whitespaces)
        if value == "''" || value == "\"\"" { return "" }
        if value.count >= 2, value.hasPrefix("'"), value.hasSuffix("'") {
            let inner = String(value.dropFirst().dropLast())
            return inner.replacingOccurrences(of: "''", with: "'")
        }
        if value.count >= 2, value.hasPrefix("\""), value.hasSuffix("\"") {
            let inner = String(value.dropFirst().dropLast())
            let wrapped = "\"" + inner + "\""
            if let data = wrapped.data(using: .utf8),
               let decoded = try? JSONDecoder().decode(String.self, from: data) {
                return decoded
            }
            return inner
        }
        if let comment = value.range(of: " #") {
            return String(value[..<comment.lowerBound]).trimmingCharacters(in: .whitespaces)
        }
        return value
    }
}
