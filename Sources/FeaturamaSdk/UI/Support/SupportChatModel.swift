import Foundation
import SwiftUI

/// State of the support conversation. Shared by all views, so unsent messages survive closing the chat.
@MainActor
final class SupportChatModel: ObservableObject {
    /// A message that is not confirmed by the server yet
    struct Outgoing: Identifiable {
        /// Sent as `clientMessageId`. A retry reuses it, so the server stores the message once.
        let id: String
        let content: String
        var images: [DraftImage]
        let createdAt: Date
        var hasFailed = false
    }

    enum Phase {
        case loading, ready, unavailable
    }

    private static var latest: SupportChatModel?

    static func current() -> SupportChatModel {
        let client = FeaturamaSdk.shared
        if let latest, latest.client === client { return latest }
        let model = SupportChatModel(client: client)
        latest = model
        return model
    }

    @Published private(set) var phase = Phase.loading
    @Published private(set) var messages: [SupportMessage] = []
    @Published private(set) var outgoing: [Outgoing] = []
    @Published private(set) var unreadCount = 0
    @Published private(set) var isOffline = false
    @Published var draft = ""
    @Published var draftImages: [DraftImage] = []

    private let client: FeaturamaSdkClient?
    private var submitterIdentifier: String?
    private var cursor: String?
    private var lastFullLoad: Date?
    private var isDelivering = false

    /// Image URLs are valid for one hour. A full load renews them in time.
    private static let fullLoadInterval: TimeInterval = 50 * 60

    init(client: FeaturamaSdkClient?) {
        self.client = client
    }

    func use(submitterIdentifier: String?) {
        self.submitterIdentifier = submitterIdentifier
    }

    // MARK: - Loading

    /// Loads new messages.
    /// - Parameter markRead: True while the user sees the chat.
    func refresh(full: Bool = false, markRead: Bool) async {
        guard let client else { return phase = .unavailable }
        let isFull = full || lastFullLoad.map { Date().timeIntervalSince($0) > Self.fullLoadInterval } ?? true
        do {
            let page = try await client.getSupportConversation(after: isFull ? nil : cursor)
            if isFull { lastFullLoad = Date() }
            merge(page.messages)
            cursor = page.cursor ?? cursor
            unreadCount = page.conversation?.unreadCount ?? 0
            isOffline = false
            phase = .ready
            if markRead, unreadCount > 0 {
                try await client.markSupportRead()
                unreadCount = 0
            }
        } catch {
            guard !Task.isCancelled else { return }
            switch error {
            case FeaturamaSdkError.notFound, FeaturamaSdkError.httpError(statusCode: 403, message: _):
                // Old server, or switched off in the project.
                phase = .unavailable
            case FeaturamaSdkError.networkError:
                isOffline = true
                if phase == .loading { phase = .ready }
            default:
                featuramaLog.error("Support chat failed to load: \(error.localizedDescription, privacy: .public)")
                if phase == .loading { phase = .ready }
            }
        }
    }

    private func merge(_ received: [SupportMessage]) {
        guard !received.isEmpty else { return }
        var byId = Dictionary(messages.map { ($0.id, $0) }, uniquingKeysWith: { $1 })
        for message in received { byId[message.id] = message }
        messages = byId.values.sorted { ($0.createdAt, $0.id) < ($1.createdAt, $1.id) }

        // A message whose response got lost comes back here.
        let confirmed = Set(received.compactMap { $0.clientMessageId?.lowercased() })
        outgoing.removeAll { confirmed.contains($0.id) }
    }

    // MARK: - Sending

    /// Shows the message right away and sends it in the background.
    func sendDraft() {
        let content = draft.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !content.isEmpty || !draftImages.isEmpty else { return }
        outgoing.append(Outgoing(
            id: UUID().uuidString.lowercased(), content: content, images: draftImages, createdAt: Date()
        ))
        draft = ""
        draftImages = []
        Task { await deliver() }
    }

    func retry(_ id: String) {
        guard let index = outgoing.firstIndex(where: { $0.id == id }), outgoing[index].hasFailed else { return }
        outgoing[index].hasFailed = false
        Task { await deliver() }
    }

    /// Sends waiting messages one after the other to keep their order.
    func deliver() async {
        guard !isDelivering, let client else { return }
        isDelivering = true
        defer { isDelivering = false }
        while let next = outgoing.first(where: { !$0.hasFailed }) {
            var images = next.images
            do {
                let attachmentIds = try await client.upload(&images)
                let result = try await client.sendSupportMessage(SendSupportMessageRequest(
                    identifier: UserIdentity.resolve(submitterIdentifier),
                    content: next.content.isEmpty ? nil : next.content,
                    attachmentIds: attachmentIds.isEmpty ? nil : attachmentIds,
                    clientMessageId: next.id
                ))
                outgoing.removeAll { $0.id == next.id }
                merge([result.message])
                isOffline = false
                phase = .ready
                Task { await PushRegistration.shared.userDidWrite() }
            } catch {
                if case FeaturamaSdkError.networkError = error { isOffline = true }
                // Uploads expire, so rejected attachments need a fresh upload.
                if case FeaturamaSdkError.httpError(statusCode: 400, message: _) = error {
                    for index in images.indices { images[index].attachmentId = nil }
                }
                // Gone if a refresh found the message on the server in the meantime.
                guard let index = outgoing.firstIndex(where: { $0.id == next.id }) else { continue }
                outgoing[index].images = images
                outgoing[index].hasFailed = true
            }
        }
    }
}
