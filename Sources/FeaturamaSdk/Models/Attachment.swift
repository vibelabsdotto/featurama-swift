import Foundation

/// An image attached to a feature request or support message
public struct Attachment: Codable, Identifiable, Sendable, Equatable {
    /// Unique identifier of the attachment
    public let id: String

    /// MIME type, for example `image/jpeg`
    public let contentType: String

    /// File size in bytes
    public let sizeBytes: Int

    /// Width in pixels, if known
    public let width: Int?

    /// Height in pixels, if known
    public let height: Int?

    /// Signed download URL. Valid until ``urlExpiresAt``; do not store it.
    public let url: URL

    /// Date when ``url`` stops working
    public let urlExpiresAt: Date

    public init(
        id: String,
        contentType: String,
        sizeBytes: Int,
        width: Int? = nil,
        height: Int? = nil,
        url: URL,
        urlExpiresAt: Date
    ) {
        self.id = id
        self.contentType = contentType
        self.sizeBytes = sizeBytes
        self.width = width
        self.height = height
        self.url = url
        self.urlExpiresAt = urlExpiresAt
    }
}

/// A one-time upload slot for an image. The bytes go to ``uploadUrl`` with exactly ``headers``.
public struct AttachmentUpload: Codable, Sendable, Equatable {
    /// ID to reference in a message or feature request after the upload
    public let attachmentId: String

    /// Destination of the raw image bytes
    public let uploadUrl: URL

    /// HTTP method of the upload
    public let method: String

    /// Headers of the upload
    public let headers: [String: String]

    /// Date when ``uploadUrl`` stops working
    public let expiresAt: Date
}
