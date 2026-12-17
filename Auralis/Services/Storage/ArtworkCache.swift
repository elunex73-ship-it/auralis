import CryptoKit
import UIKit

/// Two-level artwork cache: fast memory lookup plus a disk copy in Caches.
/// The cache is main-actor bound because it stores decoded `UIImage` values.
@MainActor
final class ArtworkCache {
    static let shared = ArtworkCache()

    private let memory = NSCache<NSString, UIImage>()
    private let directory: URL
    private let session: URLSession

    init(directory: URL? = nil) {
        let target = directory ?? Persistence.cachesDirectory.appendingPathComponent("Artwork", isDirectory: true)
        self.directory = target
        try? FileManager.default.createDirectory(at: target, withIntermediateDirectories: true)

        memory.totalCostLimit = 64 * 1024 * 1024
        memory.countLimit = 80

        let configuration = URLSessionConfiguration.ephemeral
        configuration.timeoutIntervalForRequest = 12
        configuration.timeoutIntervalForResource = 20
        configuration.requestCachePolicy = .reloadIgnoringLocalCacheData
        configuration.httpAdditionalHeaders = [
            "Accept": "image/*",
            "User-Agent": "Auralis/1.0 (iOS)"
        ]
        session = URLSession(configuration: configuration)
    }

    /// Tries each URL in order, then falls back to the disk copy. Returns nil
    /// when every source fails so the view can keep its placeholder.
    func image(for urls: [URL]) async -> UIImage? {
        for url in urls {
            if Task.isCancelled { return nil }
            let key = Self.key(for: url.absoluteString)

            if let cached = memory.object(forKey: key as NSString) {
                return cached
            }

            let fileURL = directory.appendingPathComponent(key, isDirectory: false).appendingPathExtension("img")
            if let data = try? Data(contentsOf: fileURL), let image = UIImage(data: data) {
                storeInMemory(image, key: key)
                return image
            }

            var request = URLRequest(url: url, timeoutInterval: 12)
            request.httpMethod = "GET"
            do {
                let (data, response) = try await session.data(for: request)
                guard let http = response as? HTTPURLResponse,
                      (200..<300).contains(http.statusCode),
                      let image = UIImage(data: data)
                else { continue }

                try? data.write(to: fileURL, options: .atomic)
                storeInMemory(image, key: key)
                return image
            } catch {
                continue
            }
        }
        return nil
    }

    /// Reads only from memory or disk, never from the network. Used by previews.
    func cachedImage(for urls: [URL]) -> UIImage? {
        for url in urls {
            let key = Self.key(for: url.absoluteString)
            if let cached = memory.object(forKey: key as NSString) { return cached }
            let fileURL = directory.appendingPathComponent(key, isDirectory: false).appendingPathExtension("img")
            if let data = try? Data(contentsOf: fileURL), let image = UIImage(data: data) {
                storeInMemory(image, key: key)
                return image
            }
        }
        return nil
    }

    /// Reads only from disk, off the main actor, then decodes on the main actor.
    func cachedImageFromDisk(for urls: [URL]) async -> UIImage? {
        let directory = self.directory
        let data = await Task.detached(priority: .utility) { () -> Data? in
            for url in urls {
                let key = ArtworkCache.key(for: url.absoluteString)
                let fileURL = directory
                    .appendingPathComponent(key, isDirectory: false)
                    .appendingPathExtension("img")
                if let data = try? Data(contentsOf: fileURL) {
                    return data
                }
            }
            return nil
        }.value
        guard let data = data, let image = UIImage(data: data) else { return nil }
        if let firstURL = urls.first {
            storeInMemory(image, key: Self.key(for: firstURL.absoluteString))
        }
        return image
    }

    private func storeInMemory(_ image: UIImage, key: String) {
        let cost = Int(image.size.width * image.size.height * image.scale * image.scale * 4)
        memory.setObject(image, forKey: key as NSString, cost: max(cost, 1))
    }

    nonisolated static func key(for value: String) -> String {
        let digest = SHA256.hash(data: Data(value.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }
}
