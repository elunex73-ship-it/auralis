import Foundation

/// Matching helpers ported from the reference Spotify mod's lyric sources.
/// They compare titles and artist credits loosely so searches by name find the
/// same recording without picking a cover or a namesake.
enum LyricsMatch {
    /// Lowercase letters and numbers only. Whitespace, punctuation and symbols
    /// are dropped so "Don't Stop" and "Dont Stop" compare equal.
    static func key(_ text: String) -> String {
        let dropped = CharacterSet.whitespacesAndNewlines
            .union(.punctuationCharacters)
            .union(.symbols)
        let folded = text.folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        var result = ""
        for scalar in folded.unicodeScalars where !dropped.contains(scalar) {
            result.unicodeScalars.append(scalar)
        }
        return result
    }

    /// The artist before "feat", "ft" or "with", as lyric services credit a
    /// track under its lead artist.
    static func leadArtist(_ artist: String) -> String {
        let lowered = artist.lowercased()
        for marker in [" feat", " ft", " featuring", " with "] {
            if let range = lowered.range(of: marker) {
                return String(artist[..<range.lowerBound])
            }
        }
        return artist
    }

    /// True when either credit contains the other (for example "Eminem" and
    /// "Eminem, Dido").
    static func sameArtist(_ credited: String, _ artist: String) -> Bool {
        let name = key(credited)
        let lead = key(leadArtist(artist))
        guard !name.isEmpty, !lead.isEmpty else { return false }
        return name.contains(lead) || lead.contains(name)
    }

    static func seconds(fromMillis milliseconds: Int) -> Int {
        Int((Double(milliseconds) / 1000).rounded())
    }

    /// Title with trailing bracketed or dashed qualifiers removed, so
    /// "Blinding Lights (Radio Edit)" still searches "Blinding Lights".
    static func coreTitle(_ text: String) -> String {
        let markers = ["(", "[", " - ", " – "]
        var cut = text.endIndex
        for marker in markers {
            if let range = text.range(of: marker), range.lowerBound < cut {
                cut = range.lowerBound
            }
        }
        let candidate = String(text[..<cut]).trimmingCharacters(in: .whitespacesAndNewlines)
        return candidate.isEmpty ? text.trimmingCharacters(in: .whitespacesAndNewlines) : candidate
    }

    /// True when two song titles are the same after normalizing punctuation,
    /// case and trailing qualifiers such as "(Remastered)".
    static func sameTitle(_ lhs: String, _ rhs: String) -> Bool {
        let left = key(lhs)
        let right = key(rhs)
        guard !left.isEmpty, !right.isEmpty else { return false }
        if left == right { return true }
        let leftCore = key(coreTitle(lhs))
        let rightCore = key(coreTitle(rhs))
        if !leftCore.isEmpty, leftCore == rightCore { return true }
        let shorter = left.count <= right.count ? left : right
        let longer = left.count <= right.count ? right : left
        return shorter.count >= 3 && longer.contains(shorter)
    }
}

/// Decodes a value that a service may send as either a JSON string or a
/// number (KuGou sends ids both ways).
struct FlexibleString: Decodable, Sendable {
    let value: String

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let string = try? container.decode(String.self) {
            value = string
        } else if let int = try? container.decode(Int.self) {
            value = String(int)
        } else if let double = try? container.decode(Double.self) {
            value = String(Int(double))
        } else {
            value = ""
        }
    }
}

/// Decodes an integer that may arrive as a number or a numeric string.
struct FlexibleInt: Decodable, Sendable {
    let value: Int

    init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let int = try? container.decode(Int.self) {
            value = int
        } else if let string = try? container.decode(String.self) {
            value = Int(string) ?? 0
        } else if let double = try? container.decode(Double.self) {
            value = Int(double)
        } else {
            value = 0
        }
    }
}
