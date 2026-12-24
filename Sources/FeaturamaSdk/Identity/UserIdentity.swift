import Foundation
import os

let featuramaLog = Logger(subsystem: "FeaturamaSdk", category: "sdk")

/// Current user identifier and the `identify` data that has not reached the server yet.
enum UserIdentity {
    private static let identifierKey = "featurama_identifier"
    private static let pendingKey = "featurama_pending_identify"

    private final class SyncState: @unchecked Sendable {
        let lock = NSLock()
        var revision = 0
        var isSending = false
    }
    private static let state = SyncState()

    /// Explicit identifier, else the one passed to `identify`, else the persisted device ID.
    static func resolve(_ explicit: String? = nil) -> String {
        if let explicit, !explicit.isEmpty { return explicit }
        if let stored = UserDefaults.standard.string(forKey: identifierKey) { return stored }
        return VoterIdProvider.getOrCreate()
    }

    static func setIdentifier(_ identifier: String) {
        UserDefaults.standard.set(identifier.isEmpty ? nil : identifier, forKey: identifierKey)
    }

    // MARK: Pending update

    static func enqueue(_ update: UpdateUserRequest) {
        state.lock.lock()
        defer { state.lock.unlock() }
        store(pending()?.merging(update) ?? update)
        state.revision += 1
    }

    /// Sends the stored update. A failed update stays stored for the next call.
    static func flush() {
        guard let client = FeaturamaSdk.shared, UserDefaults.standard.data(forKey: pendingKey) != nil else { return }
        Task { await flush(client: client) }
    }

    static func flush(client: FeaturamaSdkClient) async {
        while let (update, revision) = begin() {
            var isFinal = true
            do {
                _ = try await client.updateUser(update)
            } catch {
                isFinal = isPermanent(error)
                featuramaLog.error("identify failed: \(error.localizedDescription, privacy: .public)")
            }
            guard finish(revision: revision, remove: isFinal) else { return }
        }
    }

    /// Rejected data and servers without this endpoint cannot succeed later.
    private static func isPermanent(_ error: Error) -> Bool {
        switch error {
        case FeaturamaSdkError.notFound, FeaturamaSdkError.httpError(statusCode: 400, message: _),
             FeaturamaSdkError.decodingError: return true
        default: return false
        }
    }

    private static func begin() -> (UpdateUserRequest, Int)? {
        state.lock.lock()
        defer { state.lock.unlock() }
        guard !state.isSending, let update = pending() else { return nil }
        state.isSending = true
        return (update, state.revision)
    }

    /// Returns whether a newer update arrived while sending.
    private static func finish(revision: Int, remove: Bool) -> Bool {
        state.lock.lock()
        defer { state.lock.unlock() }
        state.isSending = false
        guard state.revision == revision else { return true }
        if remove { UserDefaults.standard.removeObject(forKey: pendingKey) }
        return false
    }

    private static func pending() -> UpdateUserRequest? {
        UserDefaults.standard.data(forKey: pendingKey)
            .flatMap { try? JSONDecoder().decode(UpdateUserRequest.self, from: $0) }
    }

    private static func store(_ update: UpdateUserRequest) {
        if let data = try? JSONEncoder().encode(update) {
            UserDefaults.standard.set(data, forKey: pendingKey)
        }
    }
}
