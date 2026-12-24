import Foundation

/// Decides when the board shows the shipped-request review card.
enum ShippedReview {
    struct Shipped: Equatable {
        let request: FeatureRequest
        let isOwn: Bool
    }

    private struct State: Codable {
        /// Done request IDs this device has already seen on the board.
        var knownDoneIds: [String]
        /// Requests that already triggered the card or the callback.
        var shownIds: [String]
        var lastShownAt: Date?
    }

    private static let storageKey = "featurama_shipped_review"
    private static let minInterval: TimeInterval = 90 * 24 * 60 * 60
    private static let maxStoredIds = 1000
    private static let pageSize = 100
    private static let maxPages = 3

    /// App Store review link for Apple platforms with an App Store. Nil hides the card.
    static func storeURL(_ links: ProjectConfig.ReviewLinks?) -> URL? {
        #if os(iOS) || os(macOS) || os(visionOS)
        guard let value = links?.appStoreUrl,
              var components = URLComponents(string: value),
              components.scheme?.lowercased() == "https",
              components.host?.lowercased() == "apps.apple.com"
        else { return nil }
        var items = components.percentEncodedQueryItems ?? []
        if !items.contains(where: { $0.name == "action" && $0.value == "write-review" }) {
            items.append(URLQueryItem(name: "action", value: "write-review"))
        }
        components.percentEncodedQueryItems = items
        return components.url
        #else
        return nil
        #endif
    }

    /// Compares the Done list with the previous board visit and returns at most one request
    /// this device submitted or voted for. The first visit only records a baseline.
    /// The request is offered again on the next visit until `markShown` is called.
    static func find(voterId: String, canNotify: Bool) async throws -> Shipped? {
        var done: [FeatureRequest] = []
        for page in 1...maxPages {
            let response = try await FeaturamaSdk.getRequests(
                page: page, pageSize: pageSize, filter: "done", submitterIdentifier: voterId
            )
            done += response.items
            if !response.hasNextPage || response.items.isEmpty { break }
        }
        return pick(from: done.filter { $0.status == .done }, voterId: voterId, canNotify: canNotify)
    }

    static func pick(
        from done: [FeatureRequest], voterId: String, canNotify: Bool,
        now: Date = Date(), defaults: UserDefaults = .standard
    ) -> Shipped? {
        let doneIds = done.map(\.id)
        guard let previous = load(defaults) else {
            save(State(knownDoneIds: merge([], doneIds), shownIds: [], lastShownAt: nil), defaults)
            return nil
        }

        let known = Set(previous.knownDoneIds)
        let shown = Set(previous.shownIds)
        let candidates = done
            .filter { !known.contains($0.id) && !shown.contains($0.id) }
            .map { Shipped(request: $0, isOwn: !voterId.isEmpty && $0.submitterIdentifier == voterId) }
            .filter { $0.isOwn || $0.request.hasVoted }
        let allowed = canNotify && (previous.lastShownAt.map { now.timeIntervalSince($0) >= minInterval } ?? true)
        let shipped = allowed ? (candidates.first(where: \.isOwn) ?? candidates.first) : nil

        save(State(
            knownDoneIds: merge(previous.knownDoneIds, doneIds.filter { $0 != shipped?.request.id }),
            shownIds: previous.shownIds,
            lastShownAt: previous.lastShownAt
        ), defaults)
        return shipped
    }

    /// Call when the card is on screen or the callback ran. Starts the 90 days.
    static func markShown(_ requestId: String, now: Date = Date(), defaults: UserDefaults = .standard) {
        guard var state = load(defaults) else { return }
        state.knownDoneIds = merge(state.knownDoneIds, [requestId])
        state.shownIds = merge(state.shownIds, [requestId])
        state.lastShownAt = now
        save(state, defaults)
    }

    private static func merge(_ previous: [String], _ added: [String]) -> [String] {
        var seen = Set<String>()
        let merged = (previous + added).filter { seen.insert($0).inserted }
        return Array(merged.suffix(maxStoredIds))
    }

    private static func load(_ defaults: UserDefaults) -> State? {
        defaults.data(forKey: storageKey).flatMap { try? JSONDecoder().decode(State.self, from: $0) }
    }

    private static func save(_ state: State, _ defaults: UserDefaults) {
        if let data = try? JSONEncoder().encode(state) {
            defaults.set(data, forKey: storageKey)
        }
    }
}
