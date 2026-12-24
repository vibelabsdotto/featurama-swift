import CoreGraphics
import Foundation
import ImageIO

/// An image that is ready for upload: at most 2048 pixels, JPEG or GIF, without metadata.
struct PreparedImage: Sendable {
    let data: Data
    let contentType: String

    static let maxPixelSize = 2048
    private static let quality = 0.8

    /// Runs outside the main actor. Throws `CocoaError(.fileReadCorruptFile)` for unreadable data.
    static func prepare(_ data: Data, uploads: ProjectConfig.Uploads? = nil) async throws -> PreparedImage {
        try await Task.detached(priority: .userInitiated) {
            try convert(data, uploads: uploads)
        }.value
    }

    private static func convert(_ data: Data, uploads: ProjectConfig.Uploads?) throws -> PreparedImage {
        let maxBytes = uploads?.maxBytes ?? 10_485_760
        guard let source = CGImageSourceCreateWithData(data as CFData, nil) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        if CGImageSourceGetType(source) as String? == "com.compuserve.gif",
           data.count <= maxBytes, uploads?.contentTypes?.contains("image/gif") != false {
            return PreparedImage(data: data, contentType: "image/gif")
        }
        guard let image = decode(source, maxPixelSize: maxPixelSize), let jpeg = encodeJPEG(image) else {
            throw CocoaError(.fileReadCorruptFile)
        }
        guard jpeg.count <= maxBytes else { throw CocoaError(.fileReadTooLarge) }
        return PreparedImage(data: jpeg, contentType: "image/jpeg")
    }

    /// Decodes upright and never larger than needed, without loading the full bitmap first.
    static func decode(_ source: CGImageSource, maxPixelSize: Int) -> CGImage? {
        CGImageSourceCreateThumbnailAtIndex(source, 0, [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: maxPixelSize,
        ] as CFDictionary)
    }

    static func decode(_ data: Data, maxPixelSize: Int) async -> CGImage? {
        await Task.detached(priority: .userInitiated) {
            CGImageSourceCreateWithData(data as CFData, nil).flatMap { decode($0, maxPixelSize: maxPixelSize) }
        }.value
    }

    private static func encodeJPEG(_ image: CGImage) -> Data? {
        let output = NSMutableData()
        guard let destination = CGImageDestinationCreateWithData(output, "public.jpeg" as CFString, 1, nil) else {
            return nil
        }
        CGImageDestinationAddImage(destination, flattened(image), [
            kCGImageDestinationLossyCompressionQuality: quality,
        ] as CFDictionary)
        return CGImageDestinationFinalize(destination) ? output as Data : nil
    }

    /// JPEG has no transparency. Without a white background, transparent areas turn black.
    private static func flattened(_ image: CGImage) -> CGImage {
        switch image.alphaInfo {
        case .none, .noneSkipFirst, .noneSkipLast: return image
        default: break
        }
        let rect = CGRect(x: 0, y: 0, width: image.width, height: image.height)
        guard let context = CGContext(
            data: nil, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.noneSkipLast.rawValue
        ) else { return image }
        context.setFillColor(red: 1, green: 1, blue: 1, alpha: 1)
        context.fill(rect)
        context.draw(image, in: rect)
        return context.makeImage() ?? image
    }
}
