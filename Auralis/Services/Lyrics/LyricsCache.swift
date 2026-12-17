import CryptoKit
import Foundation

/// Cache identity for a lyric: artist + title + duration. No user or track ID
/// is involved, so the same recording shares one cache entry.
struct LyricsCacheKey: Hashable, Codable, Sendable {
    let artist: String
    let title: String
    let durationSeconds: Int

    init(track: Track) {
        let seconds = track.duration.isFinite && track.duration > 0
            ? Int(track.duration.rounded())
            : 0
        self.init(artist: track.artistName, title: track.displayTitle, durationSeconds: seconds)
    }

    init(artist: String, title: String, durationSeconds: Int) {
        self.artist = Self.normalize(artist)
        self.title = Self.normalize(title)
        self.durationSeconds = max(0, durationSeconds)
    }

    var storageKey: String {
        "lyrics-v1|artist=\(artist)|title=\(title)|duration=\(durationSeconds)"
    }

    var fileName: String {
        let digest = SHA256.hash(data: Data(storageKey.utf8))
        return digest.map { String(format: "%02x", $0) }.joined() + ".json"
    }

    static func normalize(_ value: String) -> String {
        value
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }
}

/// Disk cache for merged lyric results. Files live in Caches/Auralis/Lyrics.
/// Entries are kept until iOS clears the Caches folder, so repeat plays work
/// without a network connection.
actor LyricsCache {
    static let shared = LyricsCache()

    private let directory: URL

    init(directory: URL? = nil) {
        self.directory = directory ?? Persistence.cachesDirectory.appendingPathComponent("Lyrics", isDirectory: true)
    }

    func load(for track: Track) -> Lyrics? {
        load(forKey: LyricsCacheKey(track: track))
    }

    func load(forKey key: LyricsCacheKey) -> Lyrics? {
        let url = fileURL(for: key)
        guard let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(Lyrics.self, from: data)
    }

    func save(_ lyrics: Lyrics, for track: Track) {
        save(lyrics, forKey: LyricsCacheKey(track: track))
    }

    func save(_ lyrics: Lyrics, forKey key: LyricsCacheKey) {
        guard let data = try? JSONEncoder().encode(lyrics) else { return }
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let url = fileURL(for: key)
        try? data.write(to: url, options: [.atomic])
    }

    func remove(for track: Track) {
        try? FileManager.default.removeItem(at: fileURL(for: LyricsCacheKey(track: track)))
    }

    func fileURL(for track: Track) -> URL {
        fileURL(for: LyricsCacheKey(track: track))
    }

    private func fileURL(for key: LyricsCacheKey) -> URL {
        directory.appendingPathComponent(key.fileName, isDirectory: false)
    }
}
