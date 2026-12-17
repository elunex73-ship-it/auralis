import Foundation

/// Matches a Spotify song to the closest Audius search result. Spotify sends
/// no audio to Auralis; a match only decides which catalog song to play.
enum SpotifyTrackMatcher {
    static func bestMatch(for song: SpotifySong, in candidates: [Track]) -> Track? {
        var best: (track: Track, score: Double)?
        for candidate in candidates {
            let score = matchScore(song: song, track: candidate)
            if score > 0, score > (best?.score ?? 0) {
                best = (candidate, score)
            }
        }
        return best?.track
    }

    /// Returns 0 when the candidate is not an acceptable match.
    static func matchScore(song: SpotifySong, track: Track) -> Double {
        let titleScore = titleSimilarity(song.title, track.title)
        guard titleScore >= 0.7 else { return 0 }
        let artistScore = artistSimilarity(songArtists: song.artists, trackArtist: track.artistName)
        let durationScore = durationSimilarity(song.duration, track.duration)

        let exactTitle = titleScore >= 0.95
        let looseTitle = titleScore >= 0.7
        let acceptable = (exactTitle && (artistScore >= 1 || durationScore >= 1))
            || (looseTitle && artistScore >= 1 && durationScore >= 0.5)
        guard acceptable else { return 0 }
        return titleScore * 3 + artistScore * 2 + durationScore
    }

    static func titleSimilarity(_ lhs: String, _ rhs: String) -> Double {
        let left = key(lhs)
        let right = key(rhs)
        guard !left.isEmpty, !right.isEmpty else { return 0 }
        if left == right { return 1.0 }

        let leftCore = coreTitle(lhs)
        let rightCore = coreTitle(rhs)
        if !leftCore.isEmpty, leftCore == rightCore { return 0.95 }

        let shorter = left.count <= right.count ? left : right
        let longer = left.count <= right.count ? right : left
        if shorter.count >= 3, longer.contains(shorter) { return 0.75 }
        return 0
    }

    static func artistSimilarity(songArtists: [String], trackArtist: String) -> Double {
        let candidate = key(trackArtist)
        guard !candidate.isEmpty else { return 0 }
        for artist in songArtists {
            let lead = key(LyricsMatch.leadArtist(artist))
            guard !lead.isEmpty else { continue }
            if candidate == lead { return 1.0 }
            if candidate.contains(lead) || lead.contains(candidate) { return 1.0 }
        }
        return 0
    }

    static func durationSimilarity(_ lhs: TimeInterval, _ rhs: TimeInterval) -> Double {
        guard lhs.isFinite, rhs.isFinite, lhs > 0, rhs > 0 else { return 0 }
        let delta = abs(lhs - rhs)
        if delta <= 2 { return 1.0 }
        if delta <= 6 { return 0.5 }
        return 0
    }

    private static func key(_ text: String) -> String {
        LyricsMatch.key(text)
    }

    /// Title with trailing bracketed or dashed qualifiers removed, so
    /// "Blinding Lights (Radio Edit)" still matches "Blinding Lights".
    private static func coreTitle(_ text: String) -> String {
        var value = text
        for marker in ["(", "[", " - "] {
            if let range = value.range(of: marker) {
                value = String(value[..<range.lowerBound])
            }
        }
        return key(value)
    }
}
