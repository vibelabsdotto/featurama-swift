import CoreGraphics
import Foundation

/// An image the user picked and that is not sent yet
struct DraftImage: Identifiable {
    let id = UUID()
    let image: PreparedImage
    let preview: CGImage
    /// Set after the upload, so a retry does not upload the image again.
    var attachmentId: String?

    static func make(from data: Data, uploads: ProjectConfig.Uploads?) async throws -> DraftImage {
        let image = try await PreparedImage.prepare(data, uploads: uploads)
        guard let preview = await PreparedImage.decode(
            image.data, maxPixelSize: RemoteImageStore.thumbnailPixelSize
        ) else { throw CocoaError(.fileReadCorruptFile) }
        return DraftImage(image: image, preview: preview)
    }
}

extension FeaturamaSdkClient {
    /// Uploads all images that have no attachment ID yet. `images` keeps the progress if one fails.
    @MainActor
    func upload(_ images: inout [DraftImage]) async throws -> [String] {
        for index in images.indices where images[index].attachmentId == nil {
            let image = images[index]
            let id = try await uploadImage(image.image.data, contentType: image.image.contentType)
            images[index].attachmentId = id
            RemoteImageStore.shared.setThumbnail(image.preview, for: id)
        }
        return images.compactMap(\.attachmentId)
    }
}
