import Foundation

/// How precise the timings in a lyric result really are. This is always
/// computed from parsed timestamps, never trusted from a provider's label.
enum LyricsSyncQuality: Int, Codable, Sendable, Comparable {
    case unsynced = 0
    case line = 1
    case word = 2

    static func < (lhs: LyricsSyncQuality, rhs: LyricsSyncQuality) -> Bool {
        lhs.rawValue < rhs.rawValue
    }

    var label: String {
        switch self {
        case .word: return "Word-synced"
        case .line: return "Line-synced"
        case .unsynced: return "Not timed"
        }
    }
}

/// A timed syllable inside a word. AMLL TTML can split a word into several
/// spans ("ne" + "ver") that have no space between them.
struct LyricsSyllable: Identifiable, Codable, Hashable, Sendable {
    var id = UUID()
    var text: String
    var startTime: TimeInterval
    var endTime: TimeInterval

    var hasTiming: Bool {
        startTime.isFinite && endTime.isFinite && startTime >= 0 && endTime > startTime
    }
}

/// One word (or timed segment). `text` has no surrounding spaces so it can
/// be laid out as a wrapping unit. Syllable timings are optional.
struct LyricsWord: Identifiable, Codable, Hashable, Sendable {
    var id = UUID()
    var text: String
    var startTime: TimeInterval
    var endTime: TimeInterval
    var syllables: [LyricsSyllable]? = nil

    var hasTiming: Bool {
        startTime.isFinite && endTime.isFinite && startTime >= 0 && endTime > startTime
    }

    var duration: TimeInterval {
        max(0, endTime - startTime)
    }
}

/// One lyric line. Background vocals are nested lines with their own timing.
/// Unsynced fallback lines use start and end times of 0.
struct LyricsLine: Identifiable, Codable, Hashable, Sendable {
    var id = UUID()
    var text: String
    var startTime: TimeInterval
    var endTime: TimeInterval
    var words: [LyricsWord] = []
    var backgroundLines: [LyricsLine] = []
    var agent: String? = nil

    var hasLineTiming: Bool {
        startTime.isFinite && endTime.isFinite && startTime >= 0 && endTime > startTime
    }

    var hasWordTiming: Bool {
        words.contains { $0.hasTiming }
    }
}

/// Where a lyric result came from. Stored in the cache so attribution still
/// works for saved lyrics played offline.
struct LyricsSourceInfo: Codable, Hashable, Sendable {
    var providerID: LyricsProviderID
    var providerName: String
    var providerHomepage: URL
    var resultURL: URL? = nil
    var upstreamName: String? = nil
    var upstreamURL: URL? = nil
    var creditText: String

    init(
        providerID: LyricsProviderID,
        providerName: String,
        providerHomepage: URL,
        resultURL: URL? = nil,
        upstreamName: String? = nil,
        upstreamURL: URL? = nil,
        creditText: String? = nil
    ) {
        self.providerID = providerID
        self.providerName = providerName
        self.providerHomepage = providerHomepage
        self.resultURL = resultURL
        self.upstreamName = upstreamName
        self.upstreamURL = upstreamURL
        if let creditText {
            self.creditText = creditText
        } else if let upstreamName, !upstreamName.isEmpty {
            self.creditText = "Lyrics via \(providerName) · Source: \(upstreamName)"
        } else {
            self.creditText = "Lyrics from \(providerName)"
        }
    }
}

/// A community member who timed or submitted a lyric. Shown with the lyric
/// and on the credits screen where a source gives us a name.
struct LyricsContributor: Identifiable, Codable, Hashable, Sendable {
    var name: String
    var role: String
    var url: URL?

    init(name: String, role: String = "Lyrics contributor", url: URL? = nil) {
        self.name = name
        self.role = role
        self.url = url
    }

    var id: String {
        "\(role)|\(name)|\(url?.absoluteString ?? "")"
    }
}

/// Complete lyric document for one track.
struct Lyrics: Codable, Hashable, Sendable, Identifiable {
    var trackTitle: String
    var artistName: String
    var albumName: String?
    var duration: TimeInterval
    var lines: [LyricsLine]
    var isInstrumental: Bool
    var language: String?
    var source: LyricsSourceInfo
    var contributors: [LyricsContributor]

    var id: String {
        "\(source.providerID.rawValue)|\(artistName.lowercased())|\(trackTitle.lowercased())|\(Int(duration.rounded()))"
    }

    /// Real timing only. Synced labels without parsed timestamps are unsynced.
    var syncQuality: LyricsSyncQuality {
        guard !isInstrumental else { return .unsynced }
        let hasWordTiming = lines.contains { line in
            line.words.contains(where: { $0.hasTiming })
                || line.backgroundLines.contains(where: { background in
                    background.words.contains(where: { $0.hasTiming })
                })
        }
        if hasWordTiming { return .word }
        if lines.contains(where: { $0.hasLineTiming }) { return .line }
        return .unsynced
    }

    var hasRealTiming: Bool {
        !isInstrumental && syncQuality != .unsynced
    }

    /// Index of the main line that should be highlighted at a given playback
    /// time (already adjusted for delay). The most recent line that has
    /// started stays current through short instrumental gaps.
    func activeLineIndex(at time: TimeInterval) -> Int? {
        guard syncQuality != .unsynced else { return nil }
        var active: Int?
        for (index, line) in lines.enumerated() where line.hasLineTiming {
            if line.startTime <= time {
                active = index
            } else {
                break
            }
        }
        return active
    }

    var contributorNames: String? {
        let names = contributors.map(\.name)
        return names.isEmpty ? nil : names.joined(separator: ", ")
    }

    static func plainLines(from text: String) -> [LyricsLine] {
        text.components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
            .map { LyricsLine(text: $0, startTime: 0, endTime: 0) }
    }
}
