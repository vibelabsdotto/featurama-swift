import SwiftUI
#if os(watchOS)
import WatchKit
#endif

/// The support chat as a standalone screen.
///
/// `FeaturamaView` already contains an entry to this chat. Use this view to open it from
/// anywhere else, for example from your settings. Call `FeaturamaSdk.configure(apiKey:)` first.
///
/// ```swift
/// .sheet(isPresented: $showsSupport) {
///     FeaturamaSupportView(accentColor: .indigo)
/// }
/// ```
@MainActor
public struct FeaturamaSupportView: View {
    private let accentColor: Color
    private let preferredColorScheme: ColorScheme?
    private let themeOverrides: FeaturamaThemeOverrides?
    private let onClose: (() -> Void)?
    private let strings: FeaturamaStrings
    private let submitterIdentifier: String?

    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.dismiss) private var dismiss

    /// - Parameters:
    ///   - accentColor: Color of buttons and the user's messages.
    ///   - colorScheme: Light or dark. Nil follows the system.
    ///   - theme: Single colors to replace.
    ///   - onClose: Called by the close button. Nil dismisses the view.
    ///   - strings: Texts, by default in the device language.
    ///   - submitterIdentifier: Your user ID. Nil uses the one from `FeaturamaSdk.identify`, else a device ID.
    public init(
        accentColor: Color = .blue,
        colorScheme: ColorScheme? = nil,
        theme: FeaturamaThemeOverrides? = nil,
        onClose: (() -> Void)? = nil,
        strings: FeaturamaStrings = .localized(),
        submitterIdentifier: String? = nil
    ) {
        self.accentColor = accentColor
        self.preferredColorScheme = colorScheme
        self.themeOverrides = theme
        self.onClose = onClose
        self.strings = strings
        self.submitterIdentifier = submitterIdentifier
    }

    public var body: some View {
        let colorScheme = preferredColorScheme ?? systemColorScheme
        let theme = ThemeFactory.create(accentColor: accentColor, colorScheme: colorScheme).applying(themeOverrides)
        ZStack {
            theme.background.ignoresSafeArea()
            SupportChatView(
                theme: theme,
                strings: strings,
                submitterIdentifier: submitterIdentifier,
                isBack: false,
                onClose: onClose ?? { dismiss() }
            )
        }
        .environment(\.colorScheme, colorScheme)
        .modifier(NotificationHandler(
            accentColor: accentColor, colorScheme: preferredColorScheme, theme: themeOverrides,
            strings: strings, submitterIdentifier: submitterIdentifier, showsChat: true
        ))
    }
}

/// Content of the chat, also used inside `FeaturamaView`
struct SupportChatView: View {
    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    let submitterIdentifier: String?
    let isBack: Bool
    let onClose: () -> Void

    @StateObject private var model = SupportChatModel.current()
    @State private var config: ProjectConfig?
    @FocusState private var isComposing: Bool

    private static let pollInterval: UInt64 = 5_000_000_000
    private static let maxLength = 5000

    private var isUnavailable: Bool {
        model.phase == .unavailable || (config != nil && config?.support?.enabled != true)
    }

    private var isEmpty: Bool {
        model.messages.isEmpty && model.outgoing.isEmpty
    }

    private var canSend: Bool {
        !model.draftImages.isEmpty || !model.draft.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    var body: some View {
        VStack(spacing: 0) {
            HeaderView(
                theme: theme, strings: strings, onClose: onClose, title: strings.supportTitle, isBack: isBack
            )
            if isUnavailable {
                hint(strings.supportUnavailable)
            } else {
                if model.isOffline { offlineBanner }
                if isEmpty {
                    if model.phase == .loading {
                        ProgressView().tint(theme.accent).frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        hint(strings.supportEmpty, detail: strings.supportEmptyHint)
                    }
                } else {
                    messageList
                }
                composer
            }
        }
        .task {
            model.use(submitterIdentifier: submitterIdentifier)
            config = try? await FeaturamaSdk.getConfig()
        }
        .task {
            // The first load renews image URLs and shows everything that is new.
            var isFirst = true
            while !Task.isCancelled {
                if AppActivity.isForeground {
                    await model.refresh(full: isFirst, markRead: true)
                    isFirst = false
                }
                try? await Task.sleep(nanoseconds: Self.pollInterval)
            }
        }
        .onAppear { NotificationRouter.visibleChats.add(1) }
        .onDisappear { NotificationRouter.visibleChats.add(-1) }
    }

    // MARK: - Messages

    private enum Row: Identifiable {
        case day(Date)
        case message(SupportMessage)
        case outgoing(SupportChatModel.Outgoing)

        /// A sent message keeps the ID it had while sending, so the bubble does not jump.
        var id: String {
            switch self {
            case .day(let date): return "day-\(date.timeIntervalSince1970)"
            case .message(let message): return message.clientMessageId?.lowercased() ?? message.id
            case .outgoing(let message): return message.id
            }
        }
    }

    private var rows: [Row] {
        var rows: [Row] = []
        var lastDay: Date?
        func append(_ row: Row, at date: Date) {
            let day = Calendar.current.startOfDay(for: date)
            if day != lastDay { rows.append(.day(day)) }
            lastDay = day
            rows.append(row)
        }
        for message in model.messages { append(.message(message), at: message.createdAt) }
        for message in model.outgoing { append(.outgoing(message), at: message.createdAt) }
        return rows
    }

    private var messageList: some View {
        let rows = rows
        return ScrollViewReader { proxy in
            ScrollView {
                LazyVStack(spacing: 12) {
                    ForEach(rows) { row($0) }
                }
                .padding(16)
            }
            .dismissesKeyboardOnScroll()
            .modifier(BottomAnchor())
            .onAppear { proxy.scrollTo(rows.last?.id, anchor: .bottom) }
            .onChange(of: rows.last?.id) { id in
                withAnimation { proxy.scrollTo(id, anchor: .bottom) }
            }
            .onChange(of: isComposing) { isFocused in
                guard isFocused else { return }
                Task {
                    // The list shrinks together with the keyboard animation.
                    try? await Task.sleep(nanoseconds: 300_000_000)
                    withAnimation { proxy.scrollTo(rows.last?.id, anchor: .bottom) }
                }
            }
        }
    }

    @ViewBuilder
    private func row(_ row: Row) -> some View {
        switch row {
        case .day(let date):
            Text(FeaturamaDateFormat.day(date, languageCode: strings.languageCode))
                .scaledFont(12, .semibold)
                .foregroundColor(theme.textSecondary)
                .padding(.top, 4)
                .accessibilityAddTraits(.isHeader)
        case .message(let message):
            SupportMessageView(
                theme: theme, strings: strings, isUser: message.role == .user, content: message.content,
                images: message.attachments.map(DisplayImage.remote), createdAt: message.createdAt
            )
        case .outgoing(let message):
            SupportMessageView(
                theme: theme, strings: strings, isUser: true, content: message.content,
                images: message.images.map(DisplayImage.local), createdAt: message.createdAt,
                state: message.hasFailed ? .failed : .sending, onRetry: { model.retry(message.id) }
            )
        }
    }

    private var offlineBanner: some View {
        Label(strings.offline, systemImage: "wifi.slash")
            .scaledFont(13, .medium)
            .foregroundColor(theme.warningText)
            .padding(8)
            .frame(maxWidth: .infinity)
            .background(theme.warningLight)
    }

    private func hint(_ text: String, detail: String? = nil) -> some View {
        ScrollView {
            VStack(spacing: 8) {
                Image(systemName: "bubble.left.and.bubble.right")
                    .scaledFont(36)
                    .foregroundColor(theme.accent)
                    .accessibilityHidden(true)
                    .padding(.bottom, 4)
                Text(text)
                    .scaledFont(17, .semibold)
                    .foregroundColor(theme.text)
                if let detail {
                    Text(detail)
                        .scaledFont(14)
                        .foregroundColor(theme.textSecondary)
                }
            }
            .multilineTextAlignment(.center)
            .padding(24)
            .padding(.top, 48)
            .frame(maxWidth: .infinity)
        }
        .dismissesKeyboardOnScroll()
    }

    // MARK: - Composer

    private var composer: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !model.draftImages.isEmpty {
                DraftImagesView(theme: theme, strings: strings, images: $model.draftImages)
            }
            HStack(alignment: .bottom, spacing: 8) {
                if let uploads = config?.uploads, uploads.enabled {
                    ImagePickerButton(theme: theme, strings: strings, uploads: uploads, images: $model.draftImages)
                }
                TextField(strings.supportPlaceholder, text: $model.draft, axis: .vertical)
                    .textFieldStyle(.plain)
                    .lineLimit(1...5)
                    .focused($isComposing)
                    .accessibilityLabel(strings.supportPlaceholder)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 10)
                    .frame(minHeight: 44)
                    .background(RoundedRectangle(cornerRadius: 22).fill(theme.secondary))
                    .foregroundColor(theme.text)
                    .onChange(of: model.draft) { text in
                        if text.count > Self.maxLength { model.draft = String(text.prefix(Self.maxLength)) }
                    }

                Button { model.sendDraft() } label: {
                    Image(systemName: "arrow.up")
                        .font(.system(size: 18, weight: .bold))
                        .foregroundColor(canSend ? theme.accentForeground : theme.textSecondary)
                        .frame(width: 36, height: 36)
                        .background(Circle().fill(canSend ? theme.accent : theme.secondary))
                        .frame(width: 44, height: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .disabled(!canSend)
                .accessibilityLabel(strings.send)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
        .background(theme.card.ignoresSafeArea(edges: .bottom))
        .overlay(alignment: .top) {
            Rectangle().fill(theme.border).frame(height: 0.5)
        }
    }
}

/// Opens long conversations at the end. Older systems scroll there after the first layout.
private struct BottomAnchor: ViewModifier {
    func body(content: Content) -> some View {
        if #available(iOS 17, macOS 14, tvOS 17, watchOS 10, *) {
            content.defaultScrollAnchor(.bottom)
        } else {
            content
        }
    }
}

/// `scenePhase` stays `background` in views hosted by UIKit apps, so ask the app itself.
@MainActor
private enum AppActivity {
    static var isForeground: Bool {
        #if os(iOS) || os(tvOS) || os(visionOS)
        return UIApplication.shared.applicationState != .background
        #elseif os(macOS)
        return NSApplication.shared.isActive
        #elseif os(watchOS)
        return WKApplication.shared().applicationState != .background
        #endif
    }
}
