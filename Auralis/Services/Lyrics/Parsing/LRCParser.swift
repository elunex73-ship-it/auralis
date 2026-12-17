import Foundation

/// Parses standard LRC line-synced lyrics. Lines without real timestamps are
/// ignored, so a result marked "synced" by a provider but missing timestamps
/// is never treated as line-synced.
enum LRCParser {
    private struct TimedEntry {
        let time: TimeInterval
        let text: String
    }

    static func parse(_ raw: String, duration: TimeInterval = 0) -> [LyricsLine] {
        var entries: [TimedEntry] = []

        for line in raw.components(separatedBy: .newlines) {
            let parsed = leadingTimestamps(in: line)
            guard let lastEnd = parsed.last?.endIndex else { continue }
            let rawText = String(line[lastEnd...])
            let text = stripWordTags(rawText)
                .trimmingCharacters(in: .whitespacesAndNewlines)
            for item in parsed {
                entries.append(TimedEntry(time: item.time, text: text))
            }
        }

        guard !entries.isEmpty else { return [] }
        entries.sort { $0.time < $1.time }

        var lines: [LyricsLine] = []
        for (index, entry) in entries.enumerated() {
            guard !entry.text.isEmpty else { continue }

            var end: TimeInterval?
            if index + 1 < entries.count {
                let next = entries[index + 1].time
                if next > entry.time { end = next }
            }
            if end == nil {
                if duration.isFinite, duration > entry.time {
                    end = duration
                } else {
                    end = entry.time + 4
                }
            }
            lines.append(
                LyricsLine(
                    text: entry.text,
                    startTime: entry.time,
                    endTime: max(end ?? entry.time + 4, entry.time + 0.05)
                )
            )
        }
        return lines
    }

    private static func leadingTimestamps(in line: String) -> [(time: TimeInterval, endIndex: String.Index)] {
        var results: [(time: TimeInterval, endIndex: String.Index)] = []
        var index = line.startIndex

        while index < line.endIndex {
            while index < line.endIndex, line[index].isWhitespace {
                index = line.index(after: index)
            }
            guard index < line.endIndex, line[index] == "[" else { break }
            guard let close = line[index...].firstIndex(of: "]") else { break }
            let inside = String(line[line.index(after: index)..<close])
            guard let time = parseTimestampTag(inside) else { break }
            let after = line.index(after: close)
            results.append((time, after))
            index = after
        }
        return results
    }

    /// Parses `mm:ss.xx`, `mm:ss.xxx`, `hh:mm:ss.xx`, or `mm:ss:xx`.
    static func parseTimestampTag(_ raw: String) -> TimeInterval? {
        let value = raw.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: ",", with: ".")
        guard !value.isEmpty else { return nil }

        let colonParts = value.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard colonParts.count == 2 || colonParts.count == 3 else { return nil }

        let secondsPartString: String
        let minutesString: String?
        let hoursString: String?

        if colonParts.count == 3 {
            let last = colonParts[2]
            if last.contains(".") {
                hoursString = colonParts[0]
                minutesString = colonParts[1]
                secondsPartString = last
            } else {
                // `mm:ss:xx` form where the last group is a fraction.
                hoursString = nil
                minutesString = colonParts[0]
                secondsPartString = colonParts[1] + "." + last
            }
        } else {
            hoursString = nil
            minutesString = colonParts[0]
            secondsPartString = colonParts[1]
        }

        let secondsParts = secondsPartString.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard secondsParts.count == 1 || secondsParts.count == 2 else { return nil }
        guard let secondsWhole = TimeInterval(secondsParts[0]), secondsWhole.isFinite, secondsWhole >= 0 else {
            return nil
        }
        guard let minutes = TimeInterval(minutesString ?? "0"), minutes.isFinite, minutes >= 0 else {
            return nil
        }
        guard let hours = TimeInterval(hoursString ?? "0"), hours.isFinite, hours >= 0 else {
            return nil
        }

        var fraction = 0.0
        if secondsParts.count == 2 {
            let digits = secondsParts[1]
            guard !digits.isEmpty, digits.allSatisfy({ $0.isNumber }) else { return nil }
            let padded = String((digits + "000").prefix(3))
            guard let milliseconds = TimeInterval(padded) else { return nil }
            fraction = milliseconds / 1000
        }

        let total = hours * 3600 + minutes * 60 + secondsWhole + fraction
        return total.isFinite ? total : nil
    }

    /// Removes enhanced-LRC word tags such as `<00:12.34>` from line text.
    private static func stripWordTags(_ text: String) -> String {
        var output = ""
        var insideTag = false
        for character in text {
            if character == "<" {
                insideTag = true
            } else if character == ">" {
                insideTag = false
            } else if !insideTag {
                output.append(character)
            }
        }
        return output
    }
}
