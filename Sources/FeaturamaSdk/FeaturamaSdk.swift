import Foundation

/// Main entry point for the Featurama SDK
///
/// Use this class to configure and access the SDK:
///
/// ```swift
/// // Configure the SDK (typically in AppDelegate or App init)
/// try FeaturamaSdk.configure(
///     apiKey: "fm_live_your_api_key_here",
///     baseURL: URL(string: "https://api.example.com")!
/// )
///
/// // Use the shared client
/// let requests = try await FeaturamaSdk.shared?.getRequests()
/// ```
///
/// Alternatively, create your own client instance:
///
/// ```swift
/// let config = try Configuration(apiKey: "fm_live_your_api_key_here")
/// let client = FeaturamaSdkClient(configuration: config)
/// let requests = try await client.getRequests()
/// ```
public final class FeaturamaSdk: @unchecked Sendable {
    /// The shared SDK client instance. Configure using `configure(apiKey:baseURL:timeoutInterval:)` before use.
    private final class SharedState: @unchecked Sendable {
        let lock = NSLock()
        var client: FeaturamaSdkClient?
    }
    private static let state = SharedState()

    public static var shared: FeaturamaSdkClient? {
        state.lock.lock()
        defer { state.lock.unlock() }
        return state.client
    }


    private init() {}

    /// Configures the SDK with the provided settings
    public static func configure(
        apiKey: String,
        baseURL: URL = Configuration.defaultBaseURL,
        timeoutInterval: TimeInterval = Configuration.defaultTimeoutInterval,
        appVersion: String? = nil,
        appBuild: String? = nil,
        requestsPushPermission: Bool = true
    ) throws {
        let configuration = try Configuration(
            apiKey: apiKey,
            baseURL: baseURL,
            timeoutInterval: timeoutInterval,
            appVersion: appVersion,
            appBuild: appBuild,
            requestsPushPermission: requestsPushPermission
        )
        configure(with: configuration)
    }

    /// Configures the SDK with a Configuration object
    /// - Parameter configuration: The SDK configuration
    public static func configure(with configuration: Configuration) {
        let client = FeaturamaSdkClient(configuration: configuration)
        state.lock.lock()
        state.client = client
        state.lock.unlock()
        UserIdentity.flush()
        Task { @MainActor in await PushRegistration.shared.sync() }
    }

    /// Resets the SDK, clearing the shared client instance
    public static func reset() {
        state.lock.lock()
        defer { state.lock.unlock() }
        state.client = nil
    }

    /// Returns whether the SDK has been configured
    public static var isConfigured: Bool {
        state.lock.lock()
        defer { state.lock.unlock() }
        return state.client != nil
    }
}

// MARK: - Convenience Methods

extension FeaturamaSdk {

    // MARK: Config

    /// Fetches project configuration using the shared client
    public static func getConfig() async throws -> ProjectConfig {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        UserIdentity.flush()
        return try await client.getConfig()
    }

    // MARK: Feature Requests

    /// Fetches a paginated list of feature requests using the shared client
    public static func getRequests(page: Int = 1, pageSize: Int = 20, filter: String? = nil, submitterIdentifier: String? = nil) async throws -> PaginatedResponse<FeatureRequest> {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.getRequests(page: page, pageSize: pageSize, filter: filter, submitterIdentifier: submitterIdentifier)
    }

    /// Creates a new feature request using the shared client
    public static func createRequest(_ createRequest: CreateFeatureRequest) async throws -> FeatureRequest {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        UserIdentity.flush()
        let created = try await client.createRequest(createRequest)
        Task { @MainActor in await PushRegistration.shared.userDidWrite() }
        return created
    }

    /// Updates an existing feature request using the shared client
    public static func updateRequest(id: String, updateRequest: UpdateFeatureRequest) async throws -> FeatureRequest {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.updateRequest(id: id, updateRequest: updateRequest)
    }

    // MARK: Voting

    /// Adds a vote to a feature request using the shared client
    public static func vote(requestId: String, voterIdentifier: String) async throws -> FeatureRequest {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.vote(requestId: requestId, voterIdentifier: voterIdentifier)
    }

    /// Removes a vote from a feature request using the shared client
    public static func removeVote(requestId: String, voterIdentifier: String) async throws -> FeatureRequest {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.removeVote(requestId: requestId, voterIdentifier: voterIdentifier)
    }

    /// Toggles a vote using the shared client
    public static func toggleVote(requestId: String, voterIdentifier: String) async throws -> FeatureRequest {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.toggleVote(requestId: requestId, voterIdentifier: voterIdentifier)
    }

    // MARK: Comments

    /// Fetches comments for a feature request using the shared client
    public static func getComments(requestId: String) async throws -> [Comment] {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.getComments(requestId: requestId)
    }

    /// Adds a comment to a feature request using the shared client
    public static func addComment(requestId: String, input: CreateCommentRequest) async throws -> Comment {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.addComment(requestId: requestId, input: input)
    }

    /// Votes on a comment using the shared client
    public static func voteComment(requestId: String, commentId: String, voterIdentifier: String) async throws -> Comment {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.voteComment(requestId: requestId, commentId: commentId, voterIdentifier: voterIdentifier)
    }

    /// Removes a vote from a comment using the shared client
    public static func removeCommentVote(requestId: String, commentId: String, voterIdentifier: String) async throws -> Comment {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.removeCommentVote(requestId: requestId, commentId: commentId, voterIdentifier: voterIdentifier)
    }

    /// Toggles a vote on a comment using the shared client
    public static func toggleCommentVote(requestId: String, commentId: String, voterIdentifier: String) async throws -> Comment {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.toggleCommentVote(requestId: requestId, commentId: commentId, voterIdentifier: voterIdentifier)
    }

    // MARK: User

    /// Tells the project who the user is, for example whether they pay.
    ///
    /// ```swift
    /// FeaturamaSdk.identify(isPaying: true, plan: "yearly", customerId: Purchases.shared.appUserID)
    /// ```
    ///
    /// Call it any time, also before `configure` and again whenever a value changes. It returns
    /// immediately. When the server cannot be reached, the SDK keeps the data and sends it on next use.
    ///
    /// - Parameters:
    ///   - identifier: Your user ID. The SDK remembers it and uses it for requests, votes and support
    ///     in all views that do not get their own `submitterIdentifier`. Nil keeps the current one,
    ///     initially a device ID. An empty string returns to the device ID, for example after sign-out.
    ///   - isPaying: Whether the user pays. A hint for you in the dashboard, not an entitlement check.
    ///   - plan: Plan name, at most 100 characters.
    ///   - customerId: ID at RevenueCat, Superwall, Adapty or Stripe, at most 200 characters.
    ///   - name: Display name.
    ///   - email: Email address. Support replies go there when no push notification can be delivered.
    ///   - attributes: Up to 20 custom values. Replaces all previous attributes.
    ///   - clearing: Fields to remove. All other fields that are nil stay unchanged.
    public static func identify(
        identifier: String? = nil,
        isPaying: Bool? = nil,
        plan: String? = nil,
        customerId: String? = nil,
        name: String? = nil,
        email: String? = nil,
        attributes: [String: UserAttribute]? = nil,
        clearing: Set<UpdateUserRequest.Field> = []
    ) {
        if let identifier { UserIdentity.setIdentifier(identifier) }
        UserIdentity.enqueue(UpdateUserRequest(
            identifier: UserIdentity.resolve(),
            isPaying: isPaying,
            plan: plan,
            customerId: customerId,
            name: name,
            email: email,
            attributes: attributes,
            clearing: clearing
        ))
        UserIdentity.flush()
    }

    // MARK: Uploads

    /// Prepares an image and uploads it using the shared client.
    ///
    /// Scales the image down to 2048 pixels and converts it to JPEG without metadata such as the
    /// location. GIFs stay as they are.
    /// - Parameter data: An image in any format the system can read, including HEIC.
    /// - Returns: The attachment ID for `CreateFeatureRequest` or `SendSupportMessageRequest`.
    public static func uploadImage(_ data: Data) async throws -> String {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        let image = try await PreparedImage.prepare(data)
        return try await client.uploadImage(image.data, contentType: image.contentType)
    }

    // MARK: Support

    /// Fetches the support conversation using the shared client. Never marks messages as read.
    public static func getSupportConversation(after cursor: String? = nil) async throws -> SupportConversationPage {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.getSupportConversation(after: cursor)
    }

    /// Sends a support message using the shared client
    public static func sendSupportMessage(_ input: SendSupportMessageRequest) async throws -> SupportMessageResult {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        UserIdentity.flush()
        let result = try await client.sendSupportMessage(input)
        Task { @MainActor in await PushRegistration.shared.userDidWrite() }
        return result
    }

    /// Marks all developer messages as read using the shared client
    public static func markSupportRead() async throws {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        try await client.markSupportRead()
    }

    /// Number of unread developer messages, for a badge in your own UI
    public static func getUnreadSupportCount() async throws -> Int {
        guard let client = shared else { throw FeaturamaSdkError.invalidApiKey }
        return try await client.getUnreadSupportCount()
    }

    // MARK: Push

    /// Hands the APNs device token to the SDK.
    ///
    /// Call it from `application(_:didRegisterForRemoteNotificationsWithDeviceToken:)`. The SDK detects
    /// the sandbox or production environment and registers the token once the user allowed
    /// notifications. Not needed with `FeaturamaAppDelegate`.
    public static func registerPushToken(_ deviceToken: Data) {
        Task { @MainActor in await PushRegistration.shared.receive(deviceToken) }
    }

    /// Removes the APNs token of this installation from the server
    public static func unregisterPushToken() async throws {
        try await PushRegistration.shared.unregister()
    }

    /// Opens the chat or the feature request of a tapped notification.
    ///
    /// Call it from `userNotificationCenter(_:didReceive:)` with
    /// `response.notification.request.content.userInfo`. The view with
    /// `featuramaNotificationHandler()` presents the screen, also after a cold start.
    /// - Returns: False when the notification does not come from Featurama.
    @discardableResult
    public static func handleNotificationTap(userInfo: [AnyHashable: Any]) -> Bool {
        guard let notification = FeaturamaNotification(userInfo: userInfo) else { return false }
        Task { @MainActor in NotificationRouter.shared.destination = notification }
        return true
    }
}
