import Foundation

/// Where a Featurama push notification leads
public enum FeaturamaNotification: Sendable, Equatable {
    /// A developer replied in the support chat
    case support(conversationId: String?)

    /// The status of a request changed or a developer commented on it
    case request(id: String, status: FeatureRequestStatus?)

    /// Reads the payload of a notification. Nil when it does not come from Featurama.
    public init?(userInfo: [AnyHashable: Any]) {
        let payload: [String: Any]
        switch userInfo["featurama"] {
        case let value as [String: Any]:
            payload = value
        case let value as String:
            // FCM only transports strings.
            guard let object = try? JSONSerialization.jsonObject(with: Data(value.utf8)) as? [String: Any] else {
                return nil
            }
            payload = object
        default:
            return nil
        }

        switch payload["type"] as? String {
        case "support_reply":
            self = .support(conversationId: payload["conversationId"] as? String)
        case "request_status", "request_comment":
            guard let id = payload["requestId"] as? String else { return nil }
            self = .request(id: id, status: (payload["status"] as? String).flatMap(FeatureRequestStatus.init))
        default:
            return nil
        }
    }
}
