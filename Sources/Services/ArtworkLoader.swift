import Foundation
import ImageIO
import UIKit

/// Loads artwork with a memory cache, a disk cache and one in-flight request per key.
@MainActor
final class ArtworkLoader {
    static let shared = ArtworkLoader()

    private let memory: NSCache<NSString, UIImage> = {
        let cache = NSCache<NSString, UIImage>()
        cache.countLimit = 240
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()

    private var running: [String: Task<UIImage?, Never>] = [:]
    private let session: URLSession

    private init() {
        let config = URLSessionConfiguration.default
        config.timeoutIntervalForRequest = 25
        config.requestCachePolicy = .returnCacheDataElseLoad
        session = URLSession(configuration: config)
    }

    func cached(_ key: String) -> UIImage? {
        memory.object(forKey: key as NSString)
    }

    /// Full artwork of one token, fetched from the official metadata host.
    func artwork(tokenID: Int, maxPixel: CGFloat = 640) async -> UIImage? {
        guard let url = RarityTable.shared.artworkURL(tokenID) else { return nil }
        return await image(url: url, key: "art-\(tokenID)", maxPixel: maxPixel)
    }

    /// The small market thumb (OKX CDN) for a listed token.
    func thumb(url: URL, maxPixel: CGFloat = 360) async -> UIImage? {
        await image(url: url, key: "thumb-" + url.absoluteString, maxPixel: maxPixel)
    }

    private func image(url: URL, key: String, maxPixel: CGFloat) async -> UIImage? {
        if let hit = memory.object(forKey: key as NSString) { return hit }
        if let task = running[key] { return await task.value }

        let task = Task<UIImage?, Never> { [session, maxPixel] in
            if let disk = ArtworkLoader.readDisk(key: key) {
                return ArtworkLoader.downsample(disk, maxPixel: maxPixel)
            }
            do {
                let (data, response) = try await session.data(from: url)
                if let http = response as? HTTPURLResponse, !(200...299).contains(http.statusCode) {
                    return nil
                }
                ArtworkLoader.writeDisk(data: data, key: key)
                return ArtworkLoader.downsample(data, maxPixel: maxPixel)
            } catch {
                return nil
            }
        }
        running[key] = task
        let image = await task.value
        running[key] = nil
        if let image {
            memory.setObject(image, forKey: key as NSString, cost: ArtworkLoader.cost(of: image))
        }
        return image
    }

    // MARK: - Decoding

    nonisolated static func downsample(_ data: Data, maxPixel: CGFloat) -> UIImage? {
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixel
        ]
        guard let cgImage = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else {
            return UIImage(data: data)
        }
        return UIImage(cgImage: cgImage)
    }

    nonisolated static func cost(of image: UIImage) -> Int {
        guard let cg = image.cgImage else { return 1_000_000 }
        return cg.bytesPerRow * cg.height
    }

    // MARK: - Disk

    nonisolated private static var diskFolder: URL? {
        guard let base = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first else {
            return nil
        }
        let folder = base.appendingPathComponent("artwork", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    nonisolated private static func fileName(_ key: String) -> String {
        var hash: UInt64 = 1469598103934665603
        for byte in key.utf8 {
            hash = (hash ^ UInt64(byte)) &* 1099511628211
        }
        return String(hash, radix: 16)
    }

    nonisolated private static func readDisk(key: String) -> Data? {
        guard let folder = diskFolder else { return nil }
        return try? Data(contentsOf: folder.appendingPathComponent(fileName(key)))
    }

    nonisolated private static func writeDisk(data: Data, key: String) {
        guard let folder = diskFolder else { return }
        try? data.write(to: folder.appendingPathComponent(fileName(key)), options: .atomic)
    }
}
