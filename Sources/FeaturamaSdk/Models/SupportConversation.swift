import Foundation

/// The support conversation of this installation
public struct SupportConversation: Codable, Identifiable, Sendable, Equatable {
    /// Unique identifier of the conversation
    public let id: String

    /// Current status. A new user message reopens a closed conversation.
    public let status: Status

    /// Number of developer messages the user has not read
    public let unreadCount: Int

    /// Date of the latest message
    public let lastMessageAt: Date?

    /// Date when the conversation was created
    public let createdAt: Date

    /// Status of a support conversation
    public enum Status: String, Codable, Sendable {
        case open
        case closed
    }
}

/// A message in the support conversation
public struct SupportMessage: Codable, Identifiable, Sendable, Equatable {
    /// Unique identifier of the message
    public let id: String

    /// Who wrote the message
    public let role: Role

    /// Message text. Empty for messages that only contain images.
    public let content: String

    /// Images of the message
    public let attachments: [Attachment]

    /// ID the sending client assigned, used to recognize repeated sends
    public let clientMessageId: String?

    /// Date when the message was created
    public let createdAt: Date

    /// Author of a support message
    public enum Role: String, Codable, Sendable {
        case user
        case developer
    }

    public init(
        id: String,
        role: Role,
        content: String,
        attachments: [Attachment] = [],
        clientMessageId: String? = nil,
        createdAt: Date
    ) {
        self.id = id
        self.role = role
        self.content = content
        self.attachments = attachments
        self.clientMessageId = clientMessageId
        self.createdAt = createdAt
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        id = try container.decode(String.self, forKey: .id)
        role = try container.decode(Role.self, forKey: .role)
        content = try container.decodeIfPresent(String.self, forKey: .content) ?? ""
        attachments = try container.decodeIfPresent([Attachment].self, forKey: .attachments) ?? []
        clientMessageId = try container.decodeIfPresent(String.self, forKey: .clientMessageId)
        createdAt = try container.decode(Date.self, forKey: .createdAt)
    }
}

/// The support conversation together with its messages, oldest first
public struct SupportConversationPage: Codable, Sendable, Equatable {
    /// The conversation, or nil before the first message
    public let conversation: SupportConversation?

    /// The latest messages, or only the newer ones when loaded with a cursor
    public let messages: [SupportMessage]

    /// Pass to ``FeaturamaSdk/getSupportConversation(after:)`` to load only newer messages
    public let cursor: String?
}

/// Result of sending a support message
public struct SupportMessageResult: Codable, Sendable, Equatable {
    /// The conversation after the message was added
    public let conversation: SupportConversation

    /// The stored message
    public let message: SupportMessage
}
