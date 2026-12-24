import Foundation

/// Service that delivers a push notification
public enum PushProvider: String, Codable, Sendable {
    case apns
    case fcm
    case expo
}

/// APNs environment a device token belongs to
public enum PushEnvironment: String, Codable, Sendable {
    case production
    case sandbox
}

/// DTO for registering a push token of this installation
public struct RegisterPushTokenRequest: Encodable, Sendable {
    /// Identifier of the user, the same as in feature requests and votes
    public let identifier: String

    /// Service the token belongs to
    public let provider: PushProvider

    /// The push token. For APNs the device token in hexadecimal.
    public let token: String

    /// Only for APNs
    public let environment: PushEnvironment?

    /// Language of the notifications, for example `de-DE`
    public let locale: String?

    public init(
        identifier: String,
        provider: PushProvider,
        token: String,
        environment: PushEnvironment? = nil,
        locale: String? = Locale.preferredLanguages.first
    ) {
        self.identifier = identifier
        self.provider = provider
        self.token = token
        self.environment = environment
        self.locale = locale
    }
}
