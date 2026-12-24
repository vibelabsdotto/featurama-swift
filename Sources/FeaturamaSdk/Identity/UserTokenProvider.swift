import Foundation
import Security

/// The secret that identifies this installation and opens its support conversation.
/// Created on first use and kept in the Keychain.
enum UserTokenProvider {
    private final class Cache: @unchecked Sendable {
        let lock = NSLock()
        var token: String?
    }
    private static let cache = Cache()

    static func getOrCreate() throws -> String {
        cache.lock.lock()
        defer { cache.lock.unlock() }
        if let token = cache.token { return token }
        let token = try load(service: service)
        cache.token = token
        return token
    }

    /// Apps of one team can share a Keychain group, so the entry carries the bundle ID.
    private static var service: String {
        "featurama.\(Bundle.main.bundleIdentifier ?? "app")"
    }

    /// Reads the stored token or stores a new one. Only a missing entry creates a token:
    /// replacing one that is temporarily unreadable would lose the conversation.
    static func load(service: String) throws -> String {
        if let existing = try read(service: service) { return existing }

        var bytes = [UInt8](repeating: 0, count: 32)
        let status = SecRandomCopyBytes(kSecRandomDefault, bytes.count, &bytes)
        guard status == errSecSuccess else { throw keychainError(status) }
        let token = Data(bytes).base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")

        var item = query(service: service)
        item[kSecValueData as String] = Data(token.utf8)
        // Readable for background launches, never part of a backup for another device.
        item[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        let added = SecItemAdd(item as CFDictionary, nil)
        if added == errSecDuplicateItem, let existing = try read(service: service) { return existing }
        guard added == errSecSuccess else { throw keychainError(added) }
        return token
    }

    static func query(service: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: "user-token",
        ]
    }

    private static func read(service: String) throws -> String? {
        var item = query(service: service)
        item[kSecReturnData as String] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(item as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess else { throw keychainError(status) }
        guard let data = result as? Data, let token = String(data: data, encoding: .utf8) else {
            throw keychainError(errSecDecode)
        }
        return token
    }

    private static func keychainError(_ status: OSStatus) -> Error {
        NSError(domain: NSOSStatusErrorDomain, code: Int(status))
    }
}
