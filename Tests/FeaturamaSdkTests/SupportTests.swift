import ImageIO
import XCTest
@testable import FeaturamaSdk

final class SupportTests: XCTestCase {
    private static let messageDate = "2026-12-24T10:00:00.000Z"

    private func makeClient(_ handler: @escaping StubProtocol.Handler) throws -> FeaturamaSdkClient {
        StubProtocol.handler = handler
        let session = URLSessionConfiguration.ephemeral
        session.protocolClasses = [StubProtocol.self]
        let configuration = try Configuration(apiKey: "fm_live_test", baseURL: URL(string: "https://stub.test")!)
        return FeaturamaSdkClient(configuration: configuration, sessionConfiguration: session) { "test-token" }
    }

    // MARK: Idempotent retry

    @MainActor
    func testRetryAfterLostResponseReusesMessageAndUpload() async throws {
        let sent = Recorder()
        let client = try makeClient { request, body in
            switch request.url!.path {
            case "/api/public/uploads":
                sent.add("upload")
                return (201, """
                {"attachmentId":"a1","uploadUrl":"https://stub.test/put","method":"PUT",
                 "headers":{"Content-Type":"image/jpeg"},"expiresAt":"\(Self.messageDate)"}
                """)
            case "/put":
                XCTAssertNil(request.value(forHTTPHeaderField: "X-Api-Key"), "Storage must not get the API key")
                return (200, "")
            default:
                XCTAssertEqual(request.value(forHTTPHeaderField: "X-Featurama-User-Token"), "test-token")
                let json = try JSONSerialization.jsonObject(with: body) as! [String: Any]
                let id = json["clientMessageId"] as! String
                sent.add(id)
                XCTAssertEqual(json["attachmentIds"] as? [String], ["a1"])
                if sent.values.filter({ $0 == id }).count == 1 { throw URLError(.networkConnectionLost) }
                return (200, """
                {"conversation":{"id":"c1","status":"open","unreadCount":0,"createdAt":"\(Self.messageDate)"},
                 "message":{"id":"m1","role":"user","content":"Hi","attachments":[],
                 "clientMessageId":"\(id)","createdAt":"\(Self.messageDate)"}}
                """)
            }
        }
        let model = SupportChatModel(client: client)
        model.draft = "Hi"
        model.draftImages = [try await DraftImage.make(from: Self.png(width: 20, height: 10), uploads: nil)]

        model.sendDraft()
        try await waitUntil { model.outgoing.first?.hasFailed == true }
        XCTAssertTrue(model.isOffline)

        model.retry(model.outgoing[0].id)
        try await waitUntil { model.outgoing.isEmpty }
        XCTAssertEqual(model.messages.map(\.id), ["m1"])
        XCTAssertEqual(sent.values.filter { $0 == "upload" }.count, 1)
        XCTAssertEqual(Set(sent.values).count, 2, "Both attempts must use the same clientMessageId")
    }

    // MARK: Old backend

    @MainActor
    func testOldBackendHidesSupport() async throws {
        let client = try makeClient { request, _ in
            request.url!.path.hasSuffix("/config")
                ? (200, #"{"branding":{"showBranding":true},"emailCollection":"none"}"#)
                : (404, #"{"message":"Cannot GET"}"#)
        }
        let config = try await client.getConfig()
        XCTAssertNil(config.support)
        XCTAssertNil(config.uploads)
        let unread = try await client.getUnreadSupportCount()
        XCTAssertEqual(unread, 0)

        let model = SupportChatModel(client: client)
        await model.refresh(markRead: true)
        XCTAssertEqual(model.phase, .unavailable)
    }

    func testRequestWithoutAttachmentsDecodes() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .custom { try FeaturamaDateDecoding.decode($0) }
        let request = try decoder.decode(FeatureRequest.self, from: Data("""
        {"id":"r","projectId":"p","title":"T","description":"D","status":"Done","source":"SDK",
         "voteCount":1,"submitterIdentifier":"u","createdAt":"\(Self.messageDate)"}
        """.utf8))
        XCTAssertEqual(request.attachments, [])
    }

    // MARK: Identity

    func testUserTokenIsPersistedInKeychain() throws {
        #if targetEnvironment(simulator)
        // Simulator tests without a host app have no Keychain. The FeaturamaTester scheme runs them in one.
        try XCTSkipIf(Bundle.main.bundleIdentifier == "com.apple.dt.xctest.tool")
        #endif
        let service = "featurama.tests.\(UUID().uuidString)"
        defer { SecItemDelete(UserTokenProvider.query(service: service) as CFDictionary) }
        let token = try UserTokenProvider.load(service: service)
        XCTAssertEqual(try UserTokenProvider.load(service: service), token)
        XCTAssertNotNil(token.range(of: "^[A-Za-z0-9_-]{43}$", options: .regularExpression))
    }

    func testIdentifySendsNullOnlyForClearedFieldsAndMergesPendingUpdates() throws {
        let first = UpdateUserRequest(identifier: "u", isPaying: true, plan: "pro", clearing: [.email])
        let merged = first.merging(UpdateUserRequest(identifier: "u", email: "a@b.c", clearing: [.plan]))
        // Stored as JSON between launches.
        let stored = try JSONDecoder().decode(UpdateUserRequest.self, from: JSONEncoder().encode(merged))
        let json = try JSONSerialization.jsonObject(with: JSONEncoder().encode(stored)) as! [String: Any]
        XCTAssertEqual(json["isPaying"] as? Bool, true)
        XCTAssertTrue(json["plan"] is NSNull)
        XCTAssertEqual(json["email"] as? String, "a@b.c")
        XCTAssertNil(json["name"])
        XCTAssertEqual(first.merging(UpdateUserRequest(identifier: "other")).isPaying, nil)
    }

    // MARK: Review card

    func testReviewCardIsOfferedUntilItWasVisible() throws {
        let suite = "featurama.tests.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        func done(_ id: String) -> FeatureRequest {
            FeatureRequest(
                id: id, projectId: "p", title: id, description: "", status: .done, source: .sdk, voteCount: 1,
                submitterIdentifier: "me", submitterEmail: nil, commentCount: 0, createdAt: Date(),
                deviceInfo: nil, isApproved: true
            )
        }
        func pick(_ ids: [String], daysLater: Double = 0) -> String? {
            ShippedReview.pick(
                from: ids.map(done), voterId: "me", canNotify: true,
                now: Date().addingTimeInterval(daysLater * 86_400), defaults: defaults
            )?.request.id
        }
        XCTAssertNil(pick(["a"]), "The first visit only records a baseline")
        XCTAssertEqual(pick(["a", "b"]), "b")
        XCTAssertEqual(pick(["a", "b"]), "b", "The card was never on screen")
        ShippedReview.markShown("b", defaults: defaults)
        XCTAssertNil(pick(["a", "b"], daysLater: 91))
        XCTAssertNil(pick(["a", "b", "c"], daysLater: 89))
        XCTAssertEqual(pick(["a", "b", "c", "d"], daysLater: 91), "d")
    }

    // MARK: Push

    func testNotificationPayloads() {
        XCTAssertEqual(
            FeaturamaNotification(userInfo: ["featurama": ["type": "support_reply", "conversationId": "c"]]),
            .support(conversationId: "c")
        )
        XCTAssertEqual(
            FeaturamaNotification(userInfo: ["featurama": #"{"type":"request_status","requestId":"r","status":"Done"}"#]),
            .request(id: "r", status: .done)
        )
        XCTAssertNil(FeaturamaNotification(userInfo: ["aps": ["alert": "Hi"]]))
    }

    func testPushEnvironmentFromProvisioningProfile() {
        func profile(_ value: String) -> Data {
            Data([0x30, 0x82, 0xff]) + Data("""
            <?xml version="1.0"?><plist version="1.0"><dict><key>Entitlements</key><dict>
            <key>aps-environment</key><string>\(value)</string></dict></dict></plist>
            """.utf8) + Data([0xfe, 0x00])
        }
        XCTAssertEqual(PushEnvironment.detect(profile: profile("development")), .sandbox)
        XCTAssertEqual(PushEnvironment.detect(profile: profile("production")), .production)
        XCTAssertEqual(PushEnvironment.detect(profile: nil), .production)
    }

    // MARK: Images

    func testImagesAreScaledDownToJPEGWithoutMetadata() async throws {
        let prepared = try await PreparedImage.prepare(Self.png(width: 3000, height: 1500, withLocation: true))
        XCTAssertEqual(prepared.contentType, "image/jpeg")
        let source = CGImageSourceCreateWithData(prepared.data as CFData, nil)!
        let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as! [CFString: Any]
        XCTAssertEqual(properties[kCGImagePropertyPixelWidth] as? Int, 2048)
        XCTAssertEqual(properties[kCGImagePropertyPixelHeight] as? Int, 1024)
        XCTAssertNil(properties[kCGImagePropertyGPSDictionary])
    }

    // MARK: Helpers

    @MainActor
    private func waitUntil(_ condition: () -> Bool) async throws {
        for _ in 0..<300 where !condition() { try await Task.sleep(nanoseconds: 10_000_000) }
        XCTAssertTrue(condition())
    }

    private static func png(width: Int, height: Int, withLocation: Bool = false) -> Data {
        let context = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        let data = NSMutableData()
        let destination = CGImageDestinationCreateWithData(data, "public.png" as CFString, 1, nil)!
        let location = [kCGImagePropertyGPSDictionary: [kCGImagePropertyGPSLatitude: 52.5]] as CFDictionary
        CGImageDestinationAddImage(destination, context.makeImage()!, withLocation ? location : nil)
        CGImageDestinationFinalize(destination)
        return data as Data
    }
}

private final class Recorder: @unchecked Sendable {
    private let lock = NSLock()
    private var stored: [String] = []
    var values: [String] { lock.lock(); defer { lock.unlock() }; return stored }
    func add(_ value: String) { lock.lock(); stored.append(value); lock.unlock() }
}

private final class StubProtocol: URLProtocol {
    typealias Handler = (URLRequest, Data) throws -> (Int, String)
    nonisolated(unsafe) static var handler: Handler?

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }
    override func stopLoading() { }

    override func startLoading() {
        do {
            let (status, text) = try Self.handler!(request, Self.body(of: request))
            let response = HTTPURLResponse(url: request.url!, statusCode: status, httpVersion: nil, headerFields: nil)!
            client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
            client?.urlProtocol(self, didLoad: Data(text.utf8))
            client?.urlProtocolDidFinishLoading(self)
        } catch {
            client?.urlProtocol(self, didFailWithError: error)
        }
    }

    private static func body(of request: URLRequest) -> Data {
        guard let stream = request.httpBodyStream else { return request.httpBody ?? Data() }
        stream.open()
        defer { stream.close() }
        var data = Data()
        var buffer = [UInt8](repeating: 0, count: 4096)
        while case let count = stream.read(&buffer, maxLength: buffer.count), count > 0 {
            data.append(buffer, count: count)
        }
        return data
    }
}
