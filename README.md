# Featurama Swift SDK

Native Swift SDK for [Featurama](https://featurama.app): feature requests and support chat inside your app.

Includes drop-in SwiftUI views for requests with voting and comments and for a support chat with images, push notifications, and a full API client. The UI is translated into 11 languages.

## Requirements

- iOS 16+ / macOS 13+ / tvOS 16+ / watchOS 9+
- Swift 5.9+
- Xcode 15+

## Installation

### Swift Package Manager

Add to your `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/vibelabsdotto/featurama-swift.git", from: "0.4.0")
]
```

Or in Xcode: **File → Add Package Dependencies** → paste the repository URL.

## Quick Start

Five minutes to a feedback screen with support chat. You need the project API key (`fm_live_…`) from the dashboard.

### 1. Configure and show the feedback screen

```swift
import SwiftUI
import FeaturamaSdk

@main
struct MyApp: App {
    init() {
        try? FeaturamaSdk.configure(apiKey: "fm_live_your_api_key_here")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
        }
    }
}

struct ContentView: View {
    @State private var showsFeedback = false

    var body: some View {
        Button("Feedback") { showsFeedback = true }
            .sheet(isPresented: $showsFeedback) {
                FeaturamaView(accentColor: .indigo)
            }
    }
}
```

`FeaturamaView` contains feature requests and the entry "Ask a question or report a problem", which opens the support chat. No Info.plist key is needed, also not for images.

### 2. Tell Featurama who pays

```swift
FeaturamaSdk.identify(isPaying: true, plan: "yearly", customerId: customerId)
```

Call it after launch and whenever the subscription changes. Paying users are marked in your dashboard.

### 3. Turn on push notifications

Add the **Push Notifications** capability to your target, upload your APNs key in the dashboard, and add two lines to your app. See [Push notifications](#push-notifications) if you already have an app delegate.

```swift
@main
struct MyApp: App {
    @UIApplicationDelegateAdaptor(FeaturamaAppDelegate.self) private var appDelegate  // new

    init() {
        try? FeaturamaSdk.configure(apiKey: "fm_live_your_api_key_here")
    }

    var body: some Scene {
        WindowGroup {
            ContentView()
                .featuramaNotificationHandler(accentColor: .indigo)  // new
        }
    }
}
```

That's it. The rest of this page covers details.

## Environments

The default API is `https://newapi.featurama.app`. Use the API key issued by the project on that same backend. Keys from a local, preview, or legacy backend are not interchangeable with keys from the default backend.

To use another environment, configure its origin and project key together:

```swift
try FeaturamaSdk.configure(
    apiKey: "fm_live_YOUR_PROJECT_KEY_FOR_THIS_BACKEND",
    baseURL: URL(string: "https://your-featurama-backend.example")!
)
```

Pass the origin without `/api/public`; the SDK adds the endpoint paths. The legacy `https://api.featurama.app` origin remains available as an explicit override for a project and key hosted there.

For local iPhone testing, use the Mac's LAN address rather than `localhost`, which points to the phone. Keep HTTP transport exceptions and the local address in the host app's Debug configuration only. Release apps should use HTTPS without broad App Transport Security exceptions.

Before shipping, call `getConfig()` against the intended origin with its project key. An unauthorized response means the key/origin pair needs checking, not that TLS or authorization should be disabled. Never embed dashboard session cookies or administrative credentials in the app.

Pass `identifier` to `FeaturamaSdk.identify`, or `submitterIdentifier` to a single view, to use the host application's stable user identity. Without it, the SDK persists an anonymous installation identifier in UserDefaults. Use the same identifier in direct client calls to see your own pending requests and vote state. Public list and vote responses omit email/device data and redact other submitters' identifiers.

## Identify users

```swift
FeaturamaSdk.identify(
    identifier: user.id,
    isPaying: true,
    plan: "yearly",
    customerId: customerId,          // RevenueCat, Superwall, Adapty or Stripe
    name: user.name,
    email: user.email,
    attributes: ["team": "Design", "seats": 4, "beta": true]
)
```

- All parameters are optional. A field you leave out or pass as nil stays unchanged. To remove a value, use `identify(clearing: [.plan, .email])`.
- The call returns immediately and works before `configure`. If the server cannot be reached, the SDK keeps the data and sends it on next use.
- The SDK remembers `identifier` for requests, votes and support. If you pass `submitterIdentifier` to a view, use the same value here. After sign-out, `identify(identifier: "")` returns to the anonymous installation identifier.
- `isPaying` is a hint for you in the dashboard. It does not unlock anything.
- With an `email`, support replies arrive by mail if no push notification can be delivered.

## Support chat

`FeaturamaView` shows the entry with a badge for unread replies. To open the chat from anywhere else:

```swift
.sheet(isPresented: $showsSupport) {
    FeaturamaSupportView(accentColor: .indigo)
}
```

For a badge in your own UI:

```swift
let unread = try await FeaturamaSdk.getUnreadSupportCount()
```

Users can attach up to five images per message and per feature request. The SDK scales them down to 2048 pixels, converts them to JPEG and removes metadata such as the location. The system photo picker needs no permission.

A message appears right away. If sending fails, it stays in the chat with a tap to retry and is never stored twice. The conversation belongs to the installation: its key is created on first use and kept in the Keychain. Turn the chat off in the project settings to hide the entry. Servers without support chat hide it as well.

## Push notifications

Users get a notification when you reply in the chat, comment on their request or change its status, and when a request they voted for is done.

The SDK asks for the system permission right after the first message or feature request, never at app start. It only asks in apps that forward their device token as shown here. It detects the APNs sandbox and production environment by itself.

**Without your own app delegate**, use `FeaturamaAppDelegate` as in the [Quick Start](#3-turn-on-push-notifications).

**With your own app delegate**, forward three calls. The SDK does not swizzle.

```swift
import UIKit
import UserNotifications
import FeaturamaSdk

final class AppDelegate: NSObject, UIApplicationDelegate, UNUserNotificationCenterDelegate {
    func application(
        _ application: UIApplication,
        didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]? = nil
    ) -> Bool {
        UNUserNotificationCenter.current().delegate = self
        application.registerForRemoteNotifications()  // Fetches the token. Shows no prompt.
        return true
    }

    func application(
        _ application: UIApplication,
        didRegisterForRemoteNotificationsWithDeviceToken deviceToken: Data
    ) {
        FeaturamaSdk.registerPushToken(deviceToken)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let userInfo = response.notification.request.content.userInfo
        if !FeaturamaSdk.handleNotificationTap(userInfo: userInfo) {
            // Not from Featurama: handle your own notification.
        }
        completionHandler()
    }
}
```

`featuramaNotificationHandler()` on your root view presents the chat or the request, also when the tap starts the app. For your own navigation, read the target instead:

```swift
switch FeaturamaNotification(userInfo: userInfo) {
case .support:                openSupport()          // FeaturamaSupportView()
case .request(let id, _):     openRequest(id)        // FeaturamaView(requestId: id)
case nil:                     break                  // Not from Featurama
}
```

To ask for the permission yourself, pass `requestsPushPermission: false` to `configure`. To register another kind of token, for example from Firebase, use the client:

```swift
try await FeaturamaSdk.shared?.registerPushToken(
    RegisterPushTokenRequest(identifier: userId, provider: .fcm, token: fcmToken)
)
```

`FeaturamaSdk.unregisterPushToken()` stops the notifications.

## Customize

```swift
FeaturamaView(
    accentColor: .mint,
    theme: FeaturamaThemeOverrides(
        background: Color(red: 0.94, green: 1.0, blue: 0.976),
        card: Color(red: 0.878, green: 1.0, blue: 0.953)
    ),
    onClose: { dismiss() }
)
```

## Pre-built UI

`FeaturamaView` is a full-screen SwiftUI component with:

- Paginated feature request list with New, Planned, In Progress, and Done filters
- Separate entry to the support chat with a badge for unread replies
- Create and owner-edit forms with required description, images and project-controlled email collection
- Failed submissions keep drafts and display the server error
- Detail view with comments, including comments by the owner of a pending request
- Voting and comment voting
- Dark/light mode, Dynamic Type and VoiceOver support
- Customizable accent color and theme overrides
- Localization via `FeaturamaStrings`

### Theme Overrides

Override individual colors while keeping the rest auto-generated:

```swift
let theme = FeaturamaThemeOverrides(
    background: .black,
    card: Color(white: 0.1),
    accentForeground: .white
)

FeaturamaView(accentColor: .purple, theme: theme)
```

Available override properties: `background`, `card`, `secondary`, `text`, `textSecondary`, `accent`, `accentLight`, `accentForeground`, `border`, `borderAccent`, `gray100`, `warning`, `warningLight`, `warningText`.

### Localization

All views use the device language: English, German, French, Spanish, Portuguese, Italian, Dutch, Polish, Japanese, Korean or Chinese. Other languages fall back to English.

```swift
// One fixed language, for example if your app is only available in English
FeaturamaView(accentColor: .blue, strings: .localized(.english))

// Change single texts
var strings = FeaturamaStrings.localized()
strings.title = "Wishlist"
FeaturamaView(accentColor: .blue, strings: strings)
```

`FeaturamaStrings(title: ...)` starts from the English texts.

### Review prompt after a shipped request

Set the App Store link in the project dashboard. `getConfig()` returns it as `reviewLinks.appStoreUrl`. Older servers omit the field.

When a request this device submitted or voted for has moved to Done since the last board visit, the board shows a dismissible card at the top of the list, also if the selected tab is empty: "Your idea is live", the request title and a "Rate the app" button. The button opens the App Store review page on iOS, macOS and visionOS. Without an App Store link, and on tvOS and watchOS, there is no card. Each request shows the card once, and a device sees at most one card every 90 days. Both count from the moment the card is on screen. The first board visit only records which requests are already done. Declined requests never trigger it.

The SDK never calls `requestReview`. To use it, pass `onRequestShipped`. It fires under the same rules when the card appears, or right away when no store link is set:

```swift
@Environment(\.requestReview) private var requestReview

FeaturamaView(accentColor: .blue, onRequestShipped: { _ in requestReview() })
```

The rules are the same as in the React Native SDK. The card strings are `shippedTitleOwn`, `shippedTitleVoted`, `shippedBody`, `rateApp`, `rateOpenError` and `dismiss` in `FeaturamaStrings`.

## API Client

Use the API client directly if you want to build your own UI:

```swift
// Fetch requests
let response = try await FeaturamaSdk.getRequests(page: 1, pageSize: 20, filter: "new", submitterIdentifier: "user_123")

// Create a request
let request = CreateFeatureRequest(
    title: "Dark Mode",
    description: "Add dark mode support",
    submitterIdentifier: "user_123",
    email: "user@example.com"
)
let created = try await FeaturamaSdk.createRequest(request)

// Vote after a developer approves the request. Pending requests cannot receive votes.
let updated = try await FeaturamaSdk.toggleVote(
    requestId: created.id,
    voterIdentifier: "user_456"
)

// Comments
let comments = try await FeaturamaSdk.getComments(requestId: created.id)
let comment = try await FeaturamaSdk.addComment(
    requestId: created.id,
    input: CreateCommentRequest(content: "Great idea!", authorIdentifier: "user_456")
)
```

### Images and support messages

```swift
let attachmentId = try await FeaturamaSdk.uploadImage(imageData)

let request = CreateFeatureRequest(
    title: "Dark Mode", description: "Like in this picture",
    submitterIdentifier: "user_123", attachmentIds: [attachmentId]
)

// Keep `message` and send it again after an error. Its clientMessageId prevents duplicates.
let message = SendSupportMessageRequest(identifier: "user_123", content: "The export crashes")
let result = try await FeaturamaSdk.sendSupportMessage(message)

let page = try await FeaturamaSdk.getSupportConversation()
let newer = try await FeaturamaSdk.getSupportConversation(after: page.cursor)
try await FeaturamaSdk.markSupportRead()
```

An `Attachment` has a signed `url` that is valid for one hour. Load the request or conversation again instead of storing it.

### All Methods

| Method | Description |
|--------|-------------|
| `configure(apiKey:baseURL:requestsPushPermission:)` | Initialize the SDK |
| `identify(identifier:isPaying:plan:customerId:name:email:attributes:clearing:)` | Describe the user |
| `getConfig()` | Fetch project configuration |
| `getRequests(page:pageSize:filter:submitterIdentifier:)` | List feature requests |
| `createRequest(_:)` | Create a feature request |
| `updateRequest(id:updateRequest:)` | Update a feature request |
| `vote(requestId:voterIdentifier:)` | Add a vote |
| `removeVote(requestId:voterIdentifier:)` | Remove a vote |
| `toggleVote(requestId:voterIdentifier:)` | Toggle a vote (handles conflicts) |
| `getComments(requestId:)` | Fetch comments |
| `addComment(requestId:input:)` | Add a comment |
| `voteComment(requestId:commentId:voterIdentifier:)` | Vote on a comment |
| `removeCommentVote(requestId:commentId:voterIdentifier:)` | Remove a comment vote |
| `toggleCommentVote(requestId:commentId:voterIdentifier:)` | Toggle a comment vote |
| `uploadImage(_:)` | Prepare and upload an image, returns the attachment ID |
| `getSupportConversation(after:)` | Fetch the support conversation |
| `sendSupportMessage(_:)` | Send a support message |
| `markSupportRead()` | Mark developer messages as read |
| `getUnreadSupportCount()` | Number of unread developer messages |
| `registerPushToken(_:)` | Hand over the APNs device token |
| `unregisterPushToken()` | Stop push notifications |
| `handleNotificationTap(userInfo:)` | Open the chat or request of a tapped notification |

## Error Handling

```swift
do {
    let response = try await FeaturamaSdk.getRequests()
} catch FeaturamaSdkError.unauthorized {
    // Invalid API key
} catch FeaturamaSdkError.conflict(let message) {
    // Already voted
} catch FeaturamaSdkError.httpError(let code, let message) {
    // Other HTTP error
} catch {
    // Network or decoding error
}
```

## Privacy

The package contains a `PrivacyInfo.xcprivacy` that Xcode merges into your app's privacy report. It lists what the SDK can send: user and installation identifiers, name, email, purchase status, requests, comments, support messages, images and device information (model, system version, screen size, language, app version). All of it is linked to the user and used for app functionality, none of it for tracking. Name, email, purchase status and attributes are only sent if you or the user provide them. If you send other personal data as `attributes`, add it to your own privacy details.

## Thread Safety

The API client and request/response models conform to `Sendable`. Network methods are asynchronous and may be called from any actor. Device metadata collection runs on the main actor; shared-client reads and writes and date formatters use locks. SwiftUI views run on the main actor.

## License

MIT — see [LICENSE](LICENSE) for details.
