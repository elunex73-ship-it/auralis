import Compression
import Foundation

/// KuGou: word-timed KRC lyrics for Mandarin, Cantonese and other Asian songs.
/// Ported from the reference Spotify mod's KuGou source. The KRC payload is
/// base64 of "krc1" plus zlib data XORed with a fixed key. User uploads are
/// skipped and a recording is only used when title, singer and length agree.
/// The search falls back to a second keyword order when the first finds none.
struct KuGouLyricsProvider: LyricsProvider {
    let id: LyricsProviderID = .kugou
    private let client: LyricsHTTPClient

    init(client: LyricsHTTPClient = .shared) {
        self.client = client
    }

    private static let key: [UInt8] = [64, 71, 97, 119, 94, 50, 116, 71, 81, 54, 49, 45, 206, 210, 110, 105]
    private static let maxBytes = 1 << 20

    private struct SearchResponse: Decodable {
        let candidates: [Candidate]?
    }

    private struct Candidate: Decodable {
        let id: FlexibleString?
        let accesskey: FlexibleString?
        let song: String?
        let singer: String?
        let duration: FlexibleInt?
        let product_from: String?
    }

    private struct DownloadResponse: Decodable {
        let status: FlexibleInt?
        let content: String?
    }

    func lyrics(for track: Track) async throws -> Lyrics {
        let title = track.displayTitle
        let lead = LyricsMatch.leadArtist(track.artistName)
        let titleKey = LyricsMatch.key(title)
        guard !titleKey.isEmpty, !LyricsMatch.key(lead).isEmpty else {
            throw LyricsProviderError.notFound
        }

        let milliseconds = track.duration.isFinite && track.duration > 0
            ? Int((track.duration * 1000).rounded())
            : 0
        let keywords = ["\(lead) - \(title)", "\(title) \(lead)"]

        var fitting: [(candidate: Candidate, offset: Int)] = []
        var lastError: LyricsProviderError?
        for keyword in keywords {
            do {
                let candidates = try await searchCandidates(keyword: keyword, milliseconds: milliseconds)
                fitting = Self.fittingCandidates(candidates, track: track, titleKey: titleKey, milliseconds: milliseconds)
                if !fitting.isEmpty { break }
            } catch let error as LyricsProviderError {
                switch error {
                case .notFound:
                    continue
                case .offline, .rateLimited:
                    throw error
                default:
                    lastError = error
                    continue
                }
            }
        }
        if fitting.isEmpty, let lastError { throw lastError }
        guard !fitting.isEmpty else { throw LyricsProviderError.notFound }
        fitting.sort { $0.offset < $1.offset }

        for entry in fitting.prefix(3) {
            guard let id = entry.candidate.id?.value,
                  let access = entry.candidate.accesskey?.value
            else { continue }
            var downloadComponents = URLComponents(string: "https://lyrics.kugou.com/download")
            downloadComponents?.queryItems = [
                URLQueryItem(name: "ver", value: "1"),
                URLQueryItem(name: "client", value: "pc"),
                URLQueryItem(name: "id", value: id),
                URLQueryItem(name: "accesskey", value: access),
                URLQueryItem(name: "fmt", value: "krc"),
                URLQueryItem(name: "charset", value: "utf8")
            ]
            guard let downloadURL = downloadComponents?.url else { continue }
            guard let downloadResponse = try? await client.get(downloadURL),
                  let payload = try? JSONDecoder().decode(DownloadResponse.self, from: downloadResponse.data),
                  (payload.status?.value ?? 0) == 200,
                  let content = payload.content,
                  let lines = Self.krcLines(from: content),
                  !lines.isEmpty
            else { continue }

            return Lyrics(
                trackTitle: title,
                artistName: track.artistName,
                albumName: nil,
                duration: track.duration,
                lines: lines,
                isInstrumental: false,
                language: nil,
                source: LyricsSourceInfo(
                    providerID: .kugou,
                    providerName: "KuGou",
                    providerHomepage: LyricsProviderID.kugou.homepage,
                    creditText: "Lyrics from KuGou"
                ),
                contributors: []
            )
        }

        throw LyricsProviderError.notFound
    }

    private func searchCandidates(keyword: String, milliseconds: Int) async throws -> [Candidate] {
        var components = URLComponents(string: "https://krcs.kugou.com/search")
        var items = [
            URLQueryItem(name: "ver", value: "1"),
            URLQueryItem(name: "man", value: "yes"),
            URLQueryItem(name: "client", value: "mobi"),
            URLQueryItem(name: "hash", value: ""),
            URLQueryItem(name: "album_audio_id", value: ""),
            URLQueryItem(name: "keyword", value: keyword)
        ]
        if milliseconds > 0 {
            items.append(URLQueryItem(name: "duration", value: String(milliseconds)))
        }
        components?.queryItems = items
        guard let searchURL = components?.url else { throw LyricsProviderError.invalidResponse }

        let searchResponse = try await client.get(searchURL)
        do {
            let decoded = try JSONDecoder().decode(SearchResponse.self, from: searchResponse.data)
            return decoded.candidates ?? []
        } catch {
            throw LyricsProviderError.decoding
        }
    }

    private static func fittingCandidates(
        _ candidates: [Candidate],
        track: Track,
        titleKey: String,
        milliseconds: Int
    ) -> [(candidate: Candidate, offset: Int)] {
        let lead = LyricsMatch.leadArtist(track.artistName)
        var fitting: [(candidate: Candidate, offset: Int)] = []
        for candidate in candidates {
            guard let id = candidate.id?.value, !id.isEmpty,
                  let access = candidate.accesskey?.value, !access.isEmpty
            else { continue }
            if candidate.product_from == "ugc" { continue }
            guard LyricsMatch.sameTitle(candidate.song ?? "", track.displayTitle) else { continue }
            guard LyricsMatch.sameArtist(candidate.singer ?? "", lead) else { continue }
            let length = candidate.duration?.value ?? 0
            let offset = milliseconds > 0 && length > 0 ? abs(length - milliseconds) : 0
            if milliseconds > 0, length > 0, offset > 8000 { continue }
            fitting.append((candidate, offset))
        }
        return fitting
    }

    // MARK: - KRC decoding

    private static func krcLines(from content: String) -> [LyricsLine]? {
        guard let packed = Data(base64Encoded: content, options: .ignoreUnknownCharacters),
              packed.count > 4, packed.count <= maxBytes,
              packed.prefix(4) == Data("krc1".utf8)
        else { return nil }

        let body = packed.dropFirst(4)
        var bytes = [UInt8](body)
        for index in bytes.indices {
            bytes[index] ^= key[index % key.count]
        }
        guard let inflated = inflate(Data(bytes)),
              inflated.count <= maxBytes,
              let text = String(data: inflated, encoding: .utf8)
        else { return nil }
        let lines = TimedPieceParser.parse(text, krc: true)
        return lines.isEmpty ? nil : lines
    }

    /// KuGou wraps a zlib stream (2-byte header and 4-byte checksum) around
    /// raw DEFLATE data. Apple's COMPRESSION_ZLIB decodes raw DEFLATE, so the
    /// wrapper is stripped first; the whole buffer is tried as a fallback.
    private static func inflate(_ data: Data) -> Data? {
        if data.count > 6 {
            let raw = data.subdata(in: 2..<(data.count - 4))
            if let decoded = decode(raw) { return decoded }
        }
        return decode(data)
    }

    private static func decode(_ source: Data) -> Data? {
        guard !source.isEmpty, source.count <= maxBytes else { return nil }
        var destination = [UInt8](repeating: 0, count: maxBytes)
        let written = source.withUnsafeBytes { (rawBuffer: UnsafeRawBufferPointer) -> Int in
            guard let base = rawBuffer.bindMemory(to: UInt8.self).baseAddress else { return 0 }
            return compression_decode_buffer(
                &destination,
                maxBytes,
                base,
                source.count,
                nil,
                COMPRESSION_ZLIB
            )
        }
        guard written > 0 else { return nil }
        return Data(destination.prefix(written))
    }
}
