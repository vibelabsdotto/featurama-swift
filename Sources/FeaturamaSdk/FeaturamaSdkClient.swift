import Foundation

/// Client for interacting with the Featurama API
///
/// Request and comment IDs must be nonempty URL-unreserved ASCII components
/// (`A-Z`, `a-z`, `0-9`, `-`, `.`, `_`, `~`), other than `.` or `..`.
/// Invalid IDs throw `FeaturamaSdkError.invalidURL` before sending a request.
public final class FeaturamaSdkClient: Sendable {
    let configuration: Configuration
    private let session: URLSession
    private let uploadSession: URLSession
    private let userToken: @Sendable () throws -> String
    private let encoder: JSONEncoder
    private let decoder: JSONDecoder

    /// Creates a new Featurama SDK client
    /// - Parameter configuration: The SDK configuration
    public convenience init(configuration: Configuration) {
        self.init(configuration: configuration, sessionConfiguration: .default) {
            try UserTokenProvider.getOrCreate()
        }
    }

    init(
        configuration: Configuration,
        sessionConfiguration sessionConfig: URLSessionConfiguration,
        userToken: @escaping @Sendable () throws -> String
    ) {
        self.configuration = configuration
        self.userToken = userToken

        // Conversations and signed image URLs do not belong in an on-disk cache.
        sessionConfig.urlCache = nil
        sessionConfig.timeoutIntervalForRequest = configuration.timeoutInterval
        sessionConfig.timeoutIntervalForResource = configuration.timeoutInterval
        self.session = URLSession(configuration: sessionConfig)

        // Images may take longer than an API call on a slow connection.
        sessionConfig.timeoutIntervalForResource = max(configuration.timeoutInterval, 300)
        self.uploadSession = URLSession(configuration: sessionConfig)

        self.encoder = JSONEncoder()

        self.decoder = JSONDecoder()
        self.decoder.dateDecodingStrategy = .custom { try FeaturamaDateDecoding.decode($0) }
    }

    // MARK: - Config

    /// Fetches project configuration (branding, email settings)
    public func getConfig() async throws -> ProjectConfig {
        let url = configuration.baseURL.appendingPathComponent("/api/public/config")
        let request = buildRequest(url: url, method: "GET")
        return try await execute(request)
    }

    // MARK: - Feature Requests

    /// Fetches a paginated list of feature requests
    public func getRequests(page: Int = 1, pageSize: Int = 20, filter: String? = nil, submitterIdentifier: String? = nil) async throws -> PaginatedResponse<FeatureRequest> {
        var components = URLComponents(url: configuration.baseURL.appendingPathComponent("/api/public/requests"), resolvingAgainstBaseURL: true)
        var queryItems = [
            URLQueryItem(name: "page", value: String(page)),
            URLQueryItem(name: "pageSize", value: String(pageSize))
        ]
        if let filter = filter {
            queryItems.append(URLQueryItem(name: "filter", value: filter))
        }
        if let submitterIdentifier = submitterIdentifier {
            queryItems.append(URLQueryItem(name: "submitterIdentifier", value: submitterIdentifier))
        }
        components?.queryItems = queryItems

        // URLQueryItem leaves '+' literal; form-style query parsers read it as a space.
        let encodedQuery = components?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        components?.percentEncodedQuery = encodedQuery
        guard let url = components?.url else {
            throw FeaturamaSdkError.invalidURL
        }

        let request = buildRequest(url: url, method: "GET")
        return try await execute(request)
    }

    /// Creates a new feature request with automatic device info collection
    public func createRequest(_ createRequest: CreateFeatureRequest) async throws -> FeatureRequest {
        let url = configuration.baseURL.appendingPathComponent("/api/public/requests")
        // Only requests with images need the user token.
        let hasImages = createRequest.attachmentIds?.isEmpty == false
        var request = try buildRequest(url: url, method: "POST", withUserToken: hasImages)

        var input = createRequest
        input.deviceInfo = await collectDeviceInfo(createRequest.deviceInfo)

        request.httpBody = try encoder.encode(input)
        let created: FeatureRequest = try await execute(request)
        return created.withVotingState(true)
    }

    /// Updates an existing feature request
    public func updateRequest(id: String, updateRequest: UpdateFeatureRequest) async throws -> FeatureRequest {
        let url = try resourceURL("requests", id)
        var request = buildRequest(url: url, method: "PUT")
        request.httpBody = try encoder.encode(updateRequest)
        return try await execute(request)
    }

    // MARK: - Voting

    /// Adds a vote to a feature request
    public func vote(requestId: String, voterIdentifier: String) async throws -> FeatureRequest {
        let url = try resourceURL("requests", requestId, "vote")
        var request = buildRequest(url: url, method: "POST")
        let voteRequest = VoteRequest(voterIdentifier: voterIdentifier)
        request.httpBody = try encoder.encode(voteRequest)
        let updated: FeatureRequest = try await execute(request)
        return updated.withVotingState(true)
    }

    /// Removes a vote from a feature request
    public func removeVote(requestId: String, voterIdentifier: String) async throws -> FeatureRequest {
        var components = URLComponents(url: try resourceURL("requests", requestId, "vote"), resolvingAgainstBaseURL: true)
        components?.queryItems = [
            URLQueryItem(name: "voterIdentifier", value: voterIdentifier)
        ]

        // URLQueryItem leaves '+' literal; form-style query parsers read it as a space.
        let encodedQuery = components?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        components?.percentEncodedQuery = encodedQuery
        guard let url = components?.url else {
            throw FeaturamaSdkError.invalidURL
        }

        let request = buildRequest(url: url, method: "DELETE")
        let updated: FeatureRequest = try await execute(request)
        return updated.withVotingState(false)
    }

    /// Toggles a vote on a feature request.
    /// If the user has not voted, adds a vote. If already voted (409 Conflict),
    /// removes the vote instead.
    public func toggleVote(requestId: String, voterIdentifier: String) async throws -> FeatureRequest {
        do {
            return try await vote(requestId: requestId, voterIdentifier: voterIdentifier)
        } catch {
            if case FeaturamaSdkError.conflict = error {
                return try await removeVote(requestId: requestId, voterIdentifier: voterIdentifier)
            }
            throw error
        }
    }

    // MARK: - Comments

    /// Fetches comments for a feature request
    public func getComments(requestId: String) async throws -> [Comment] {
        let url = try resourceURL("requests", requestId, "comments")
        let request = buildRequest(url: url, method: "GET")
        return try await execute(request)
    }

    /// Adds a comment to a feature request
    public func addComment(requestId: String, input: CreateCommentRequest) async throws -> Comment {
        let url = try resourceURL("requests", requestId, "comments")
        var request = buildRequest(url: url, method: "POST")
        request.httpBody = try encoder.encode(input)
        return try await execute(request)
    }

    /// Votes on a comment
    public func voteComment(requestId: String, commentId: String, voterIdentifier: String) async throws -> Comment {
        let url = try resourceURL("requests", requestId, "comments", commentId, "vote")
        var request = buildRequest(url: url, method: "POST")
        let body = VoteRequest(voterIdentifier: voterIdentifier)
        request.httpBody = try encoder.encode(body)
        return try await execute(request)
    }

    /// Removes a vote from a comment
    public func removeCommentVote(requestId: String, commentId: String, voterIdentifier: String) async throws -> Comment {
        var components = URLComponents(
            url: try resourceURL("requests", requestId, "comments", commentId, "vote"),
            resolvingAgainstBaseURL: true
        )
        components?.queryItems = [
            URLQueryItem(name: "voterIdentifier", value: voterIdentifier)
        ]
        // URLQueryItem leaves '+' literal; form-style query parsers read it as a space.
        let encodedQuery = components?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
        components?.percentEncodedQuery = encodedQuery
        guard let url = components?.url else {
            throw FeaturamaSdkError.invalidURL
        }
        let request = buildRequest(url: url, method: "DELETE")
        return try await execute(request)
    }

    /// Toggles a vote on a comment (add if not voted, remove if already voted via 409)
    public func toggleCommentVote(requestId: String, commentId: String, voterIdentifier: String) async throws -> Comment {
        do {
            return try await voteComment(requestId: requestId, commentId: commentId, voterIdentifier: voterIdentifier)
        } catch {
            if case FeaturamaSdkError.conflict = error {
                return try await removeCommentVote(requestId: requestId, commentId: commentId, voterIdentifier: voterIdentifier)
            }
            throw error
        }
    }

    // MARK: - User

    /// Updates what the project knows about the user and links this installation to them.
    ///
    /// ``FeaturamaSdk/identify(identifier:isPaying:plan:customerId:name:email:attributes:clearing:)``
    /// does the same and retries after a failure.
    public func updateUser(_ input: UpdateUserRequest) async throws -> UserProfile {
        var request = try buildUserRequest("user", method: "PUT")
        request.httpBody = try encoder.encode(input)
        return try await execute(request)
    }

    // MARK: - Uploads

    /// Requests a one-time upload slot for an image
    public func createUpload(contentType: String, sizeBytes: Int) async throws -> AttachmentUpload {
        struct Body: Encodable {
            let contentType: String
            let sizeBytes: Int
        }
        var request = try buildUserRequest("uploads", method: "POST")
        request.httpBody = try encoder.encode(Body(contentType: contentType, sizeBytes: sizeBytes))
        return try await execute(request)
    }

    /// Uploads image bytes as they are and returns the attachment ID
    public func uploadImage(_ data: Data, contentType: String) async throws -> String {
        let upload = try await createUpload(contentType: contentType, sizeBytes: data.count)
        var request = URLRequest(url: upload.uploadUrl)
        request.httpMethod = upload.method
        for (name, value) in upload.headers { request.setValue(value, forHTTPHeaderField: name) }

        let response: URLResponse
        do {
            (_, response) = try await uploadSession.upload(for: request, from: data)
        } catch {
            throw FeaturamaSdkError.networkError(error)
        }
        let statusCode = (response as? HTTPURLResponse)?.statusCode ?? 0
        guard (200..<300).contains(statusCode) else {
            // The body comes from the storage service and says nothing to a user.
            throw FeaturamaSdkError.httpError(statusCode: statusCode, message: nil)
        }
        return upload.attachmentId
    }

    // MARK: - Support

    /// Fetches the support conversation of this installation. Never marks messages as read.
    /// - Parameter cursor: ``SupportConversationPage/cursor`` of an earlier page to load only newer messages.
    public func getSupportConversation(after cursor: String? = nil) async throws -> SupportConversationPage {
        var request = try buildUserRequest("support", "conversation", method: "GET")
        if let cursor, let url = request.url {
            var components = URLComponents(url: url, resolvingAgainstBaseURL: true)
            components?.queryItems = [URLQueryItem(name: "after", value: cursor)]
            // URLQueryItem leaves '+' literal; form-style query parsers read it as a space.
            let encodedQuery = components?.percentEncodedQuery?.replacingOccurrences(of: "+", with: "%2B")
            components?.percentEncodedQuery = encodedQuery
            request.url = components?.url
        }
        return try await execute(request)
    }

    /// Sends a support message. Repeating a `clientMessageId` returns the stored message.
    public func sendSupportMessage(_ input: SendSupportMessageRequest) async throws -> SupportMessageResult {
        var request = try buildUserRequest("support", "messages", method: "POST")
        var input = input
        input.deviceInfo = await collectDeviceInfo(input.deviceInfo)
        request.httpBody = try encoder.encode(input)
        return try await execute(request)
    }

    /// Marks all developer messages as read
    public func markSupportRead() async throws {
        struct Response: Decodable { let unreadCount: Int }
        var request = try buildUserRequest("support", "read", method: "POST")
        request.httpBody = Data("{}".utf8)
        let _: Response = try await execute(request)
    }

    /// Number of unread developer messages. Zero when the server has no support chat.
    public func getUnreadSupportCount() async throws -> Int {
        do {
            return try await getSupportConversation().conversation?.unreadCount ?? 0
        } catch FeaturamaSdkError.notFound {
            return 0
        } catch FeaturamaSdkError.httpError(statusCode: 403, message: _) {
            return 0
        }
    }

    // MARK: - Push

    /// Registers a push token for this installation
    public func registerPushToken(_ input: RegisterPushTokenRequest) async throws {
        var request = try buildUserRequest("push-token", method: "PUT")
        request.httpBody = try encoder.encode(input)
        let _: PushTokenResponse = try await execute(request)
    }

    /// Removes the push token of this installation
    public func unregisterPushToken(provider: PushProvider = .apns) async throws {
        var request = try buildUserRequest("push-token", method: "DELETE")
        request.httpBody = try encoder.encode(["provider": provider])
        let _: PushTokenResponse = try await execute(request)
    }

    // MARK: - Private Helpers

    private struct PushTokenResponse: Decodable {
        let registered: Bool
    }

    /// Request for an endpoint that identifies the installation by its user token
    private func buildUserRequest(_ components: String..., method: String) throws -> URLRequest {
        var url = configuration.baseURL.appendingPathComponent("/api/public")
        for component in components { url.appendPathComponent(component) }
        return try buildRequest(url: url, method: method, withUserToken: true)
    }

    private func buildRequest(url: URL, method: String, withUserToken: Bool) throws -> URLRequest {
        var request = buildRequest(url: url, method: method)
        if withUserToken {
            request.setValue(try userToken(), forHTTPHeaderField: "X-Featurama-User-Token")
        }
        return request
    }

    private func collectDeviceInfo(_ provided: DeviceInfoData?) async -> DeviceInfoData {
        var deviceInfo = await MainActor.run { provided ?? DeviceInfoProvider.collect() }
        if let appVersion = configuration.appVersion {
            deviceInfo.appVersion = appVersion
        }
        if let appBuild = configuration.appBuild {
            deviceInfo.appBuild = appBuild
        }
        return deviceInfo
    }

    private func resourceURL(_ components: String...) throws -> URL {
        // appendingPathComponent does not escape embedded slashes. Reject them,
        // percent-encoded delimiters and dot segments rather than changing an ID
        // or relying on server/proxy decoding to keep it within one path segment.
        let allowed = CharacterSet(charactersIn: "ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789-._~")
        var url = configuration.baseURL.appendingPathComponent("/api/public")
        for component in components {
            guard !component.isEmpty,
                  component != ".", component != "..",
                  component.rangeOfCharacter(from: allowed.inverted) == nil else {
                throw FeaturamaSdkError.invalidURL
            }
            url.appendPathComponent(component)
        }
        return url
    }

    private func buildRequest(url: URL, method: String) -> URLRequest {
        var request = URLRequest(url: url)
        request.httpMethod = method
        request.setValue(configuration.apiKey, forHTTPHeaderField: "X-Api-Key")
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue("application/json", forHTTPHeaderField: "Accept")
        return request
    }

    private func execute<T: Decodable>(_ request: URLRequest) async throws -> T {
        let data: Data
        let response: URLResponse

        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw FeaturamaSdkError.networkError(error)
        }

        guard let httpResponse = response as? HTTPURLResponse else {
            throw FeaturamaSdkError.networkError(URLError(.badServerResponse))
        }

        switch httpResponse.statusCode {
        case 200..<300:
            do {
                return try decoder.decode(T.self, from: data)
            } catch {
                throw FeaturamaSdkError.decodingError(error)
            }
        case 401:
            throw FeaturamaSdkError.unauthorized
        case 404:
            throw FeaturamaSdkError.notFound
        case 409:
            let message = extractErrorMessage(from: data) ?? "Resource conflict"
            throw FeaturamaSdkError.conflict(message: message)
        default:
            let message = extractErrorMessage(from: data)
            throw FeaturamaSdkError.httpError(statusCode: httpResponse.statusCode, message: message)
        }
    }

    private func extractErrorMessage(from data: Data) -> String? {
        struct ErrorResponse: Decodable {
            let message: String?
            let error: String?
            let title: String?
        }

        if let errorResponse = try? decoder.decode(ErrorResponse.self, from: data) {
            return errorResponse.message ?? errorResponse.error ?? errorResponse.title
        }

        return String(data: data, encoding: .utf8)
    }
}
