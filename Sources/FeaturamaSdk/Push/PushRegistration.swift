import Foundation
import UserNotifications
#if canImport(UIKit)
import UIKit
#elseif canImport(AppKit)
import AppKit
#endif

/// Asks for the push permission at the right moment and keeps the APNs token registered.
@MainActor
final class PushRegistration {
    static let shared = PushRegistration()

    private static let registeredKey = "featurama_push_registered"

    private var deviceToken: String?
    /// Set by `FeaturamaAppDelegate`, which forwards every token.
    var usesAppDelegate = false
    /// The user wrote something, but the app has not forwarded a token yet.
    private var isWaitingForToken = false

    func receive(_ token: Data) async {
        deviceToken = token.map { String(format: "%02x", $0) }.joined()
        if isWaitingForToken {
            isWaitingForToken = false
            await requestPermission()
        }
        await sync()
    }

    /// Call after a support message or feature request reached the server.
    ///
    /// Asks for the permission only if the app forwards its token to the SDK. Otherwise no
    /// notification could arrive, and the system prompt would be wasted.
    func userDidWrite() async {
        #if !os(tvOS)
        guard let client = FeaturamaSdk.shared, client.configuration.requestsPushPermission,
              await authorizationStatus() != .denied else { return }
        if deviceToken == nil, !usesAppDelegate {
            isWaitingForToken = true
            #if os(iOS) || os(visionOS)
            UIApplication.shared.registerForRemoteNotifications()
            #elseif os(macOS)
            NSApplication.shared.registerForRemoteNotifications()
            #endif
        } else {
            await requestPermission()
            await sync()
        }
        #endif
    }

    /// Registers the token if notifications are allowed and removes it if the user turned them off.
    /// A registered token without permission would keep the email fallback from working.
    func sync() async {
        guard let deviceToken, let client = FeaturamaSdk.shared else { return }
        do {
            switch await authorizationStatus() {
            case .notDetermined:
                break
            case .denied:
                if UserDefaults.standard.bool(forKey: Self.registeredKey) { try await unregister() }
            default:
                try await client.registerPushToken(RegisterPushTokenRequest(
                    identifier: UserIdentity.resolve(),
                    provider: .apns,
                    token: deviceToken,
                    environment: .current
                ))
                UserDefaults.standard.set(true, forKey: Self.registeredKey)
            }
        } catch {
            // Repeated on the next launch, when the app forwards the token again.
            featuramaLog.error("Push registration failed: \(error.localizedDescription, privacy: .public)")
        }
    }

    func unregister() async throws {
        guard let client = FeaturamaSdk.shared else { throw FeaturamaSdkError.invalidApiKey }
        try await client.unregisterPushToken()
        UserDefaults.standard.removeObject(forKey: Self.registeredKey)
    }

    private func authorizationStatus() async -> UNAuthorizationStatus {
        await withCheckedContinuation { continuation in
            UNUserNotificationCenter.current().getNotificationSettings {
                continuation.resume(returning: $0.authorizationStatus)
            }
        }
    }

    private func requestPermission() async {
        // The system shows its prompt only once and answers right away afterwards.
        _ = try? await UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .badge, .sound])
    }
}

extension PushEnvironment {
    /// APNs environment of the running app. Development builds carry a provisioning profile with
    /// the `development` entitlement; App Store and TestFlight builds have no profile.
    static let current: PushEnvironment = {
        #if targetEnvironment(simulator)
        return .sandbox
        #else
        #if os(macOS) || targetEnvironment(macCatalyst)
        let url = Bundle.main.bundleURL.appendingPathComponent("Contents/embedded.provisionprofile")
        #else
        let url = Bundle.main.bundleURL.appendingPathComponent("embedded.mobileprovision")
        #endif
        return detect(profile: try? Data(contentsOf: url))
        #endif
    }()

    /// The profile is a signed container around a plist.
    static func detect(profile: Data?) -> PushEnvironment {
        guard let profile,
              let start = profile.range(of: Data("<?xml".utf8)),
              let end = profile.range(of: Data("</plist>".utf8), in: start.lowerBound..<profile.endIndex),
              let plist = try? PropertyListSerialization.propertyList(
                from: profile.subdata(in: start.lowerBound..<end.upperBound), format: nil
              ) as? [String: Any],
              let entitlements = plist["Entitlements"] as? [String: Any]
        else { return .production }
        let value = entitlements["aps-environment"] ?? entitlements["com.apple.developer.aps-environment"]
        return value as? String == "development" ? .sandbox : .production
    }
}
