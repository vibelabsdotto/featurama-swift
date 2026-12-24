import Foundation

/// What the project knows about the user after ``FeaturamaSdkClient/updateUser(_:)``
public struct UserProfile: Codable, Sendable, Equatable {
    public let identifier: String
    /// Nil means unknown
    public let isPaying: Bool?
    public let plan: String?
    public let customerId: String?
    public let name: String?
    public let email: String?
    public let attributes: [String: UserAttribute]?
}

/// Value of a custom user attribute: text, number or boolean
///
/// ```swift
/// ["team": "Design", "seats": 4, "beta": true, "country": .string(country)]
/// ```
public enum UserAttribute: Codable, Sendable, Equatable {
    case string(String)
    case number(Double)
    case bool(Bool)

    public init(from decoder: Decoder) throws {
        let container = try decoder.singleValueContainer()
        if let value = try? container.decode(Bool.self) {
            self = .bool(value)
        } else if let value = try? container.decode(Double.self) {
            self = .number(value)
        } else {
            self = .string(try container.decode(String.self))
        }
    }

    public func encode(to encoder: Encoder) throws {
        var container = encoder.singleValueContainer()
        switch self {
        case .string(let value): try container.encode(value)
        case .number(let value): try container.encode(value)
        case .bool(let value): try container.encode(value)
        }
    }
}

extension UserAttribute: ExpressibleByStringLiteral, ExpressibleByBooleanLiteral,
    ExpressibleByIntegerLiteral, ExpressibleByFloatLiteral {
    public init(stringLiteral value: String) { self = .string(value) }
    public init(booleanLiteral value: Bool) { self = .bool(value) }
    public init(integerLiteral value: Int) { self = .number(Double(value)) }
    public init(floatLiteral value: Double) { self = .number(value) }
}
