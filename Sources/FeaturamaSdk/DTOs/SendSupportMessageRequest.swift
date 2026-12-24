import Foundation

/// DTO for sending a support message. Needs text, at least one image, or both.
public struct SendSupportMessageRequest: Encodable, Sendable {
    /// Identifier of the user, the same as in feature requests and votes
    public let identifier: String

    /// Message text, at most 5000 characters
    public let content: String?

    /// IDs of uploaded images. See ``FeaturamaSdk/uploadImage(_:)``.
    public let attachmentIds: [String]?

    /// UUID of this message. Send the same value again when retrying, so the message is stored once.
    public let clientMessageId: String

    /// Optional email for replies
    public let email: String?

    /// Device information (auto-populated by the SDK)
    public var deviceInfo: DeviceInfoData?

    public init(
        identifier: String,
        content: String? = nil,
        attachmentIds: [String]? = nil,
        clientMessageId: String = UUID().uuidString.lowercased(),
        email: String? = nil
    ) {
        self.identifier = identifier
        self.content = content
        self.attachmentIds = attachmentIds
        self.clientMessageId = clientMessageId
        self.email = email
        self.deviceInfo = nil
    }
}
