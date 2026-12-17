import CryptoKit
import Foundation

/// Disk cache for raw Audius JSON responses. Every successful response is
/// stored, and a failed network request falls back to the newest saved copy.
actor ResponseCache {
    static let shared = ResponseCache()

    private let directory: URL

    init(directory: URL? = nil) {
        let target = directory ?? Persistence.cachesDirectory.appendingPathComponent("Catalog", isDirectory: true)
        self.directory = target
        try? FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)
    }

    func data(for url: URL) -> Data? {
        try? Data(contentsOf: fileURL(for: url))
    }

    func store(_ data: Data, for url: URL) {
        try? FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        try? data.write(to: fileURL(for: url), options: .atomic)
    }

    private func fileURL(for url: URL) -> URL {
        directory.appendingPathComponent(Self.key(for: url.absoluteString), isDirectory: false)
            .appendingPathExtension("json")
    }

    private static func key(for value: String) -> String {
        let digest = SHA256.hash(data: Data(value.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
