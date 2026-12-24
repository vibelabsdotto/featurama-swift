import CoreGraphics
import Foundation

/// Loads attachment images into memory. Keyed by attachment ID, because signed URLs change.
@MainActor
final class RemoteImageStore {
    static let shared = RemoteImageStore()

    static let thumbnailPixelSize = 800

    private final class Entry {
        let image: CGImage
        init(_ image: CGImage) { self.image = image }
    }

    private let cache: NSCache<NSString, Entry> = {
        let cache = NSCache<NSString, Entry>()
        cache.totalCostLimit = 64 * 1024 * 1024
        return cache
    }()
    // Signed URLs must not end up in an on-disk cache.
    private let session = URLSession(configuration: .ephemeral)

    func thumbnail(for attachmentId: String) -> CGImage? {
        cache.object(forKey: attachmentId as NSString)?.image
    }

    func setThumbnail(_ image: CGImage, for attachmentId: String) {
        cache.setObject(Entry(image), forKey: attachmentId as NSString, cost: image.bytesPerRow * image.height)
    }

    func loadThumbnail(_ attachment: Attachment) async -> CGImage? {
        if let cached = thumbnail(for: attachment.id) { return cached }
        guard let image = await load(attachment, maxPixelSize: Self.thumbnailPixelSize) else { return nil }
        setThumbnail(image, for: attachment.id)
        return image
    }

    func load(_ attachment: Attachment, maxPixelSize: Int) async -> CGImage? {
        guard let (data, response) = try? await session.data(from: attachment.url),
              (response as? HTTPURLResponse).map({ (200..<300).contains($0.statusCode) }) != false
        else { return nil }
        return await PreparedImage.decode(data, maxPixelSize: maxPixelSize)
    }
}
