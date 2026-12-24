import Foundation

/// Project configuration returned by the API
public struct ProjectConfig: Codable, Sendable {
    /// Branding settings
    public let branding: Branding

    /// Email collection setting
    public let emailCollection: EmailCollection

    /// Optional store links. Older servers omit this field.
    public let reviewLinks: ReviewLinks?

    /// Support chat setting. Older servers omit this field; the chat is hidden then.
    public let support: Support?

    /// Image upload setting. Older servers omit this field; image buttons are hidden then.
    public let uploads: Uploads?

    /// Support chat configuration
    public struct Support: Codable, Sendable {
        /// Whether users can open the support chat
        public let enabled: Bool
    }

    /// Image upload configuration
    public struct Uploads: Codable, Sendable {
        /// Whether users can attach images
        public let enabled: Bool

        /// Largest accepted file in bytes
        public let maxBytes: Int?

        /// Most images per message or feature request
        public let maxPerMessage: Int?

        /// Accepted MIME types
        public let contentTypes: [String]?
    }

    public struct ReviewLinks: Codable, Sendable {
        public let appStoreUrl: String?
        public let playStoreUrl: String?

        public init(appStoreUrl: String? = nil, playStoreUrl: String? = nil) {
            self.appStoreUrl = appStoreUrl
            self.playStoreUrl = playStoreUrl
        }
    }

    /// Branding configuration
    public struct Branding: Codable, Sendable {
        /// Whether to show "Powered by Featurama" branding
        public let showBranding: Bool
    }

    /// Email collection mode
    public enum EmailCollection: String, Codable, Sendable {
        case none
        case optional
        case required
    }
}
