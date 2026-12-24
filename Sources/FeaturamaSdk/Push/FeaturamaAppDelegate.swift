#if os(iOS) || os(visionOS)
import UIKit
import UserNotifications

/// App delegate that connects push notifications with the SDK.
///
/// For apps without their own app delegate:
///
/// ```swift
/// @main
/// struct MyApp: App {
///     @UIApplicationDelegateAdaptor(FeaturamaAppDelegate.self) private var appDelegate
/// }
/// ```
///
/// Forwards the device token, opens tapped notifications and shows notifications while the app is in
/// the foreground. It never asks for the push permission. Apps with their own delegate call
/// ``FeaturamaSdk/registerPushToken(_:)`` and ``FeaturamaSdk/handleNotificationTap(userInfo:)`` instead.
open class FeaturamaAppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    open func application(
        _ application: UIApplication,
        willFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        // Must be set before launch finishes, or a tap that starts the app is lost.
        UNUserNotificationCenter.current().delegate = self
        PushRegistration.shared.usesAppDelegate = true
        // Fetches the device token. This does not show a prompt.
        application.registerForRemoteNotifications()
        return true
    }

    open func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        FeaturamaSdk.registerPushToken(deviceToken)
    }

    open func application(
        _ application: UIApplication,
        didFailToRegisterForRemoteNotificationsWithError error: Error
    ) {
        featuramaLog.error("No APNs device token: \(error.localizedDescription, privacy: .public)")
        // 3000: The app has no push entitlement, so asking for the permission makes no sense.
        if (error as NSError).domain == NSCocoaErrorDomain, (error as NSError).code == 3000 {
            PushRegistration.shared.usesAppDelegate = false
        }
    }

    nonisolated open func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        FeaturamaSdk.handleNotificationTap(userInfo: response.notification.request.content.userInfo)
        completionHandler()
    }

    nonisolated open func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        if case .support = FeaturamaNotification(userInfo: notification.request.content.userInfo),
           !NotificationRouter.visibleChats.isZero {
            // The open chat shows the reply itself.
            completionHandler([])
        } else {
            completionHandler([.banner, .list, .sound])
        }
    }
}
#endif
