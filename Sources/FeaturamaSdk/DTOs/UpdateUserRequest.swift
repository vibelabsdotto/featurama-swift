import Foundation

/// DTO for updating what the project knows about the user.
/// Nil fields stay unchanged on the server; fields in ``clearing`` are removed.
public struct UpdateUserRequest: Codable, Sendable, Equatable {
    /// Identifier of the user, the same as in feature requests and votes
    public let identifier: String

    /// Whether the user pays. A hint for the developer, not an entitlement check.
    public var isPaying: Bool?

    /// Plan name, at most 100 characters
    public var plan: String?

    /// ID at RevenueCat, Superwall, Adapty or Stripe, at most 200 characters
    public var customerId: String?

    /// Display name
    public var name: String?

    /// Email address
    public var email: String?

    /// Custom attributes, at most 20. Replaces all previous attributes.
    public var attributes: [String: UserAttribute]?

    /// Fields to remove on the server
    public var clearing: Set<Field>

    /// A user field that can be removed
    public enum Field: String, CaseIterable, Sendable, CodingKey {
        case isPaying, plan, customerId, name, email, attributes
    }

    private enum CodingKeys: String, CodingKey {
        case identifier
    }

    public init(
        identifier: String,
        isPaying: Bool? = nil,
        plan: String? = nil,
        customerId: String? = nil,
        name: String? = nil,
        email: String? = nil,
        attributes: [String: UserAttribute]? = nil,
        clearing: Set<Field> = []
    ) {
        self.identifier = identifier
        self.isPaying = isPaying
        self.plan = plan
        self.customerId = customerId
        self.name = name
        self.email = email
        self.attributes = attributes
        self.clearing = clearing
    }

    public init(from decoder: Decoder) throws {
        identifier = try decoder.container(keyedBy: CodingKeys.self).decode(String.self, forKey: .identifier)
        let fields = try decoder.container(keyedBy: Field.self)
        isPaying = try fields.decodeIfPresent(Bool.self, forKey: .isPaying)
        plan = try fields.decodeIfPresent(String.self, forKey: .plan)
        customerId = try fields.decodeIfPresent(String.self, forKey: .customerId)
        name = try fields.decodeIfPresent(String.self, forKey: .name)
        email = try fields.decodeIfPresent(String.self, forKey: .email)
        attributes = try fields.decodeIfPresent([String: UserAttribute].self, forKey: .attributes)
        clearing = Set(try Field.allCases.filter { try fields.contains($0) && fields.decodeNil(forKey: $0) })
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.container(keyedBy: CodingKeys.self)
        try container.encode(identifier, forKey: .identifier)
        var fields = encoder.container(keyedBy: Field.self)
        // Null removes a value on the server, so it is only sent for `clearing`.
        for field in clearing { try fields.encodeNil(forKey: field) }
        try fields.encodeIfPresent(isPaying, forKey: .isPaying)
        try fields.encodeIfPresent(plan, forKey: .plan)
        try fields.encodeIfPresent(customerId, forKey: .customerId)
        try fields.encodeIfPresent(name, forKey: .name)
        try fields.encodeIfPresent(email, forKey: .email)
        try fields.encodeIfPresent(attributes, forKey: .attributes)
    }

    /// Adds a newer update for the same user on top of this one.
    func merging(_ newer: UpdateUserRequest) -> UpdateUserRequest {
        guard newer.identifier == identifier else { return newer }
        func value<T>(_ field: Field, _ old: T?, _ new: T?) -> T? {
            new ?? (newer.clearing.contains(field) ? nil : old)
        }
        var merged = UpdateUserRequest(
            identifier: identifier,
            isPaying: value(.isPaying, isPaying, newer.isPaying),
            plan: value(.plan, plan, newer.plan),
            customerId: value(.customerId, customerId, newer.customerId),
            name: value(.name, name, newer.name),
            email: value(.email, email, newer.email),
            attributes: value(.attributes, attributes, newer.attributes)
        )
        merged.clearing = clearing.union(newer.clearing)
        return merged
    }
}
