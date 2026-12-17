import Foundation

/// Parses the AMLL TTML subset used by word-synced lyrics: line timing,
/// timed word/syllable spans, background vocals (`ttm:role="x-bg"`), and
/// contributor logins from `amll:meta`. Translation and romanization spans are
/// skipped. Timing can be seconds, `s` suffix, `MM:SS.fff`, or `HH:MM:SS.fff`.
struct TTMLParseResult: Sendable {
    let lines: [LyricsLine]
    let language: String?
    let authorLogins: [String]
}

enum TTMLTime {
    static func parse(_ raw: String?) -> TimeInterval? {
        guard let raw else { return nil }
        let text = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return nil }

        if text.hasSuffix("s") || text.hasSuffix("S") {
            let number = String(text.dropLast())
            guard let value = TimeInterval(number), value.isFinite, value >= 0 else { return nil }
            return value
        }

        let parts = text.split(separator: ":", omittingEmptySubsequences: false).map(String.init)
        guard parts.count >= 1, parts.count <= 3 else { return nil }

        let secondsString = parts[parts.count - 1]
        let secondParts = secondsString.split(separator: ".", omittingEmptySubsequences: false).map(String.init)
        guard secondParts.count == 1 || secondParts.count == 2 else { return nil }
        guard !secondParts[0].isEmpty,
              let wholeSeconds = TimeInterval(secondParts[0]),
              wholeSeconds.isFinite,
              wholeSeconds >= 0
        else { return nil }

        var seconds = wholeSeconds
        if secondParts.count == 2 {
            let fraction = secondParts[1]
            guard !fraction.isEmpty, fraction.allSatisfy({ $0.isNumber }) else { return nil }
            let padded = String((fraction + "000").prefix(3))
            guard let milliseconds = TimeInterval(padded) else { return nil }
            seconds += milliseconds / 1000
        }

        switch parts.count {
        case 1:
            return seconds
        case 2:
            guard let minutes = TimeInterval(parts[0]), minutes.isFinite, minutes >= 0 else { return nil }
            return minutes * 60 + seconds
        case 3:
            guard let hours = TimeInterval(parts[0]), let minutes = TimeInterval(parts[1]),
                  hours.isFinite, minutes.isFinite, hours >= 0, minutes >= 0
            else { return nil }
            return hours * 3600 + minutes * 60 + seconds
        default:
            return nil
        }
    }
}

enum TTMLParser {
    private static let skippedAuxiliaryRoles: Set<String> = ["x-translation", "x-roman"]

    static func parse(_ xml: String) -> TTMLParseResult? {
        let cleaned = xml.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleaned.isEmpty, cleaned.utf8.count <= 2_000_000,
              let data = cleaned.data(using: .utf8)
        else { return nil }

        let builder = TTMLDOMBuilder()
        let parser = XMLParser(data: data)
        parser.shouldProcessNamespaces = false
        parser.shouldResolveExternalEntities = false
        parser.delegate = builder
        guard parser.parse(), let root = builder.root, root.localName == "tt" else {
            return nil
        }

        let timingMode = root.attributeSuffix("timing")?.lowercased()
        let allowWordTiming = timingMode != "line"

        var lines: [LyricsLine] = []
        for paragraph in root.descendants(localName: "p") {
            let role = paragraph.attributeSuffix("role")?.lowercased() ?? ""
            if skippedAuxiliaryRoles.contains(role) { continue }

            if role == "x-bg" {
                if let background = parseBackground(paragraph, allowWordTiming: allowWordTiming),
                   let lastIndex = lines.indices.last {
                    lines[lastIndex].backgroundLines.append(background)
                }
                continue
            }

            let paragraphBegin = TTMLTime.parse(paragraph.attributeSuffix("begin"))
            let paragraphDuration = TTMLTime.parse(paragraph.attributeSuffix("dur"))
            let paragraphEnd = TTMLTime.parse(paragraph.attributeSuffix("end"))
                ?? paragraphBegin.flatMap { begin in paragraphDuration.map { begin + $0 } }

            let inline = parseInline(
                children: paragraph.children,
                allowWordTiming: allowWordTiming,
                fallbackEnd: paragraphEnd
            )

            var text = inline.plainText
            if !inline.words.isEmpty {
                text = inline.words.map(\.text).joined(separator: " ")
            }
            if text.isEmpty {
                text = normalizeWhitespace(
                    collectText(paragraph, skippingRoles: skippedAuxiliaryRoles.union(["x-bg"]))
                )
            }
            guard !text.isEmpty else { continue }

            let wordsStart = inline.words.map(\.startTime).min()
            let wordsEnd = inline.words.map(\.endTime).max()
            let agent = paragraph.attributeSuffix("agent")

            if let start = paragraphBegin ?? wordsStart {
                var end = paragraphEnd ?? wordsEnd ?? (start + 2.0)
                if end <= start {
                    if let wordsEnd, wordsEnd > start {
                        end = wordsEnd
                    } else if let paragraphEnd, paragraphEnd > start {
                        end = paragraphEnd
                    } else {
                        end = start + 2.0
                    }
                }
                if let wordsEnd, wordsEnd > end {
                    end = wordsEnd
                }
                lines.append(
                    LyricsLine(
                        text: text,
                        startTime: start,
                        endTime: max(end, start + 0.05),
                        words: allowWordTiming ? inline.words : [],
                        backgroundLines: inline.backgrounds,
                        agent: agent
                    )
                )
            } else {
                // A paragraph with no line or word timing is a plain fallback,
                // never counted as line-synced.
                lines.append(
                    LyricsLine(
                        text: text,
                        startTime: 0,
                        endTime: 0,
                        words: [],
                        backgroundLines: inline.backgrounds,
                        agent: agent
                    )
                )
            }
        }

        let timed = lines.enumerated()
            .filter { $0.element.hasLineTiming }
            .sorted { lhs, rhs in
                if lhs.element.startTime == rhs.element.startTime {
                    return lhs.offset < rhs.offset
                }
                return lhs.element.startTime < rhs.element.startTime
            }
            .map(\.element)
        let untimed = lines.filter { !$0.hasLineTiming }

        var authors: [String] = []
        for meta in root.descendants(localName: "meta") {
            guard let key = meta.attributes["key"], key == "ttmlAuthorGithubLogin",
                  let value = meta.attributes["value"]?.trimmingCharacters(in: .whitespacesAndNewlines),
                  !value.isEmpty,
                  !authors.contains(where: { $0.caseInsensitiveCompare(value) == .orderedSame })
            else { continue }
            authors.append(value)
        }

        let rawLanguage = root.attributeSuffix("lang")?.trimmingCharacters(in: .whitespacesAndNewlines)
        let language = (rawLanguage?.isEmpty ?? true) ? nil : rawLanguage

        return TTMLParseResult(lines: timed + untimed, language: language, authorLogins: authors)
    }

    // MARK: - Background vocals

    private static func parseBackground(_ span: TTMLNode, allowWordTiming: Bool) -> LyricsLine? {
        let outerStart = TTMLTime.parse(span.attributeSuffix("begin"))
        let outerDuration = TTMLTime.parse(span.attributeSuffix("dur"))
        let outerEnd = TTMLTime.parse(span.attributeSuffix("end"))
            ?? outerStart.flatMap { start in outerDuration.map { start + $0 } }

        let inline = parseInline(
            children: span.children,
            allowWordTiming: allowWordTiming,
            fallbackEnd: outerEnd ?? outerStart.map { $0 + 2.0 }
        )
        let text = inline.words.isEmpty
            ? inline.plainText
            : inline.words.map(\.text).joined(separator: " ")
        guard !text.isEmpty else { return nil }

        let firstWordStart = inline.words.first?.startTime
        let lastWordEnd = inline.words.last?.endTime
        guard let start = outerStart ?? firstWordStart else { return nil }

        let rawEnd = outerEnd ?? lastWordEnd ?? (start + 1.5)
        let end = max(max(rawEnd, lastWordEnd ?? 0), start + 0.2)
        return LyricsLine(
            text: text,
            startTime: start,
            endTime: end,
            words: allowWordTiming ? inline.words : [],
            backgroundLines: [],
            agent: span.attributeSuffix("agent")
        )
    }

    // MARK: - Inline words and plain text

    private struct InlineResult {
        var words: [LyricsWord] = []
        var backgrounds: [LyricsLine] = []
        var plainText: String = ""
    }

    private struct SyllableDraft {
        let text: String
        let start: TimeInterval
        let explicitEnd: TimeInterval?
    }

    private static func parseInline(
        children: [TTMLChild],
        allowWordTiming: Bool,
        fallbackEnd: TimeInterval?
    ) -> InlineResult {
        var result = InlineResult()
        var plain = ""
        var drafts: [SyllableDraft] = []
        var pendingWhitespace = false

        func finalizeWord() {
            defer { drafts.removeAll() }
            guard !drafts.isEmpty else { return }
            let text = drafts.map(\.text).joined().trimmingCharacters(in: .whitespacesAndNewlines)
            guard !text.isEmpty else { return }

            var syllables: [LyricsSyllable] = []
            for (index, draft) in drafts.enumerated() {
                var end = draft.explicitEnd ?? 0
                if end <= draft.start {
                    if index + 1 < drafts.count {
                        end = drafts[index + 1].start
                    } else if let fallbackEnd, fallbackEnd > draft.start {
                        end = fallbackEnd
                    } else {
                        end = draft.start + 0.35
                    }
                }
                if end <= draft.start { end = draft.start + 0.1 }
                syllables.append(
                    LyricsSyllable(text: draft.text, startTime: draft.start, endTime: end)
                )
            }
            guard let first = syllables.first, let last = syllables.last else { return }
            let word = LyricsWord(
                text: text,
                startTime: first.startTime,
                endTime: max(last.endTime, first.startTime + 0.05),
                syllables: syllables.count > 1 ? syllables : nil
            )
            result.words.append(word)
        }

        for child in children {
            switch child {
            case .text(let string):
                plain += string
                if string.contains(where: { $0.isWhitespace }) {
                    pendingWhitespace = true
                    finalizeWord()
                }

            case .node(let node):
                let role = node.attributeSuffix("role")?.lowercased() ?? ""
                if skippedAuxiliaryRoles.contains(role) { continue }

                if role == "x-bg" {
                    finalizeWord()
                    pendingWhitespace = false
                    if let background = parseBackground(node, allowWordTiming: allowWordTiming) {
                        result.backgrounds.append(background)
                    }
                    continue
                }

                let rawText = collectText(
                    node,
                    skippingRoles: skippedAuxiliaryRoles.union(["x-bg"])
                )
                plain += rawText
                let trimmed = rawText.trimmingCharacters(in: .whitespacesAndNewlines)
                let leadingSpace = rawText.first?.isWhitespace ?? false
                let trailingSpace = rawText.last?.isWhitespace ?? false

                let begin = TTMLTime.parse(node.attributeSuffix("begin"))
                let explicitEnd = TTMLTime.parse(node.attributeSuffix("end"))
                    ?? TTMLTime.parse(node.attributeSuffix("dur")).flatMap { duration in
                        begin.map { $0 + duration }
                    }

                if allowWordTiming, let begin, begin.isFinite, begin >= 0 {
                    if trimmed.isEmpty {
                        if rawText.contains(where: { $0.isWhitespace }) {
                            pendingWhitespace = true
                        }
                        finalizeWord()
                        continue
                    }
                    if pendingWhitespace || leadingSpace { finalizeWord() }
                    pendingWhitespace = false
                    drafts.append(
                        SyllableDraft(
                            text: normalizeWhitespace(trimmed),
                            start: begin,
                            explicitEnd: explicitEnd
                        )
                    )
                    if trailingSpace {
                        pendingWhitespace = true
                        finalizeWord()
                    }
                } else {
                    // Untimed text or a Line-timed paragraph: keep it for the
                    // line's plain text; never invent word timing.
                    if trimmed.isEmpty {
                        if rawText.contains(where: { $0.isWhitespace }) { pendingWhitespace = true }
                    } else {
                        if pendingWhitespace || !drafts.isEmpty { finalizeWord() }
                        pendingWhitespace = trailingSpace
                    }
                }
            }
        }

        finalizeWord()
        result.plainText = normalizeWhitespace(plain)
        return result
    }

    private static func collectText(_ node: TTMLNode, skippingRoles: Set<String>) -> String {
        var output = ""
        for child in node.children {
            switch child {
            case .text(let string):
                output += string
            case .node(let nested):
                let role = nested.attributeSuffix("role")?.lowercased() ?? ""
                if skippingRoles.contains(role) { continue }
                output += collectText(nested, skippingRoles: skippingRoles)
            }
        }
        return output
    }

    private static func normalizeWhitespace(_ text: String) -> String {
        text.split(whereSeparator: { $0.isWhitespace }).joined(separator: " ")
    }
}

// MARK: - Lightweight XML tree

private enum TTMLChild {
    case node(TTMLNode)
    case text(String)
}

private final class TTMLNode {
    let name: String
    let attributes: [String: String]
    var children: [TTMLChild] = []

    init(name: String, attributes: [String: String]) {
        self.name = name
        self.attributes = attributes
    }

    var localName: String {
        if let colon = name.lastIndex(of: ":") {
            return String(name[name.index(after: colon)...])
        }
        return name
    }

    func attributeSuffix(_ suffix: String) -> String? {
        if let direct = attributes[suffix] { return direct }
        let wanted = ":" + suffix
        for (key, value) in attributes where key.hasSuffix(wanted) {
            return value
        }
        return nil
    }

    func descendants(localName target: String) -> [TTMLNode] {
        var found: [TTMLNode] = []
        for child in children {
            guard case .node(let node) = child else { continue }
            if node.localName == target {
                found.append(node)
            }
            found.append(contentsOf: node.descendants(localName: target))
        }
        return found
    }
}

private final class TTMLDOMBuilder: NSObject, XMLParserDelegate {
    var root: TTMLNode?
    private var stack: [TTMLNode] = []

    func parser(
        _ parser: XMLParser,
        didStartElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?,
        attributes attributeDict: [String: String]
    ) {
        let node = TTMLNode(name: qName ?? elementName, attributes: attributeDict)
        if let parent = stack.last {
            parent.children.append(.node(node))
        } else if root == nil {
            root = node
        }
        stack.append(node)
    }

    func parser(_ parser: XMLParser, foundCharacters string: String) {
        stack.last?.children.append(.text(string))
    }

    func parser(_ parser: XMLParser, foundCDATA CDATABlock: Data) {
        if let string = String(data: CDATABlock, encoding: .utf8) {
            stack.last?.children.append(.text(string))
        }
    }

    func parser(
        _ parser: XMLParser,
        didEndElement elementName: String,
        namespaceURI: String?,
        qualifiedName qName: String?
    ) {
        if !stack.isEmpty {
            stack.removeLast()
        }
    }
}
