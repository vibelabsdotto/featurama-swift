import SwiftUI

/// Brings a tapped notification to the topmost view that can show it.
@MainActor
final class NotificationRouter: ObservableObject {
    static let shared = NotificationRouter()

    /// Number of chats on screen. A reply that is already visible needs no banner.
    nonisolated static let visibleChats = VisibleCounter()

    @Published var destination: FeaturamaNotification?
    /// Handlers on screen. The last one lies on top, because sheets appear after their presenter.
    @Published private var handlers: [UUID] = []

    func add(_ id: UUID) { if !handlers.contains(id) { handlers.append(id) } }
    func remove(_ id: UUID) { handlers.removeAll { $0 == id } }

    func isWaiting(for id: UUID) -> Bool { destination != nil && handlers.last == id }

    /// Returns the waiting destination if this handler is on top. Each destination is returned once.
    func take(_ id: UUID) -> FeaturamaNotification? {
        guard isWaiting(for: id) else { return nil }
        defer { destination = nil }
        return destination
    }
}

/// Read from notification callbacks, which may run outside the main actor
final class VisibleCounter: @unchecked Sendable {
    private let lock = NSLock()
    private var count = 0

    func add(_ value: Int) {
        lock.lock()
        defer { lock.unlock() }
        count += value
    }

    var isZero: Bool {
        lock.lock()
        defer { lock.unlock() }
        return count == 0
    }
}

/// Presents the screen of a tapped notification on top of the view.
struct NotificationHandler: ViewModifier {
    let accentColor: Color
    let colorScheme: ColorScheme?
    let theme: FeaturamaThemeOverrides?
    let strings: FeaturamaStrings
    let submitterIdentifier: String?
    /// The view already shows the chat, so a support reply needs no second one.
    var showsChat = false

    private enum Destination: Identifiable {
        case chat
        case request(String)

        var id: String {
            switch self {
            case .chat: return "chat"
            case .request(let id): return id
            }
        }
    }

    @ObservedObject private var router = NotificationRouter.shared
    @State private var id = UUID()
    @State private var presented: Destination?

    func body(content: Content) -> some View {
        content
            .onAppear {
                router.add(id)
                handle()
            }
            .onDisappear { router.remove(id) }
            .onChange(of: router.isWaiting(for: id)) { if $0 { handle() } }
            .sheet(item: $presented) { destination in
                switch destination {
                case .chat:
                    FeaturamaSupportView(
                        accentColor: accentColor, colorScheme: colorScheme, theme: theme,
                        strings: strings, submitterIdentifier: submitterIdentifier
                    )
                case .request(let requestId):
                    FeaturamaView(
                        accentColor: accentColor, colorScheme: colorScheme, theme: theme,
                        strings: strings, submitterIdentifier: submitterIdentifier, requestId: requestId
                    )
                }
            }
    }

    private func handle() {
        switch router.take(id) {
        case .support: if !showsChat { presented = .chat }
        case .request(let requestId, _): presented = .request(requestId)
        case nil: break
        }
    }
}

extension View {
    /// Opens the support chat or the feature request when the user taps a Featurama notification.
    ///
    /// Add it once to the root view of your app. Works with `FeaturamaAppDelegate` or your own call of
    /// `FeaturamaSdk.handleNotificationTap(userInfo:)`, also when the tap starts the app.
    ///
    /// ```swift
    /// WindowGroup {
    ///     ContentView().featuramaNotificationHandler(accentColor: .indigo)
    /// }
    /// ```
    public func featuramaNotificationHandler(
        accentColor: Color = .blue,
        colorScheme: ColorScheme? = nil,
        theme: FeaturamaThemeOverrides? = nil,
        strings: FeaturamaStrings = .localized(),
        submitterIdentifier: String? = nil
    ) -> some View {
        modifier(NotificationHandler(
            accentColor: accentColor, colorScheme: colorScheme, theme: theme,
            strings: strings, submitterIdentifier: submitterIdentifier
        ))
    }
}
