import SwiftUI

/// A chat bubble with its time or sending state
struct SupportMessageView: View {
    enum State: Equatable {
        case sent, sending, failed
    }

    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    let isUser: Bool
    let content: String
    let images: [DisplayImage]
    let createdAt: Date
    var state = State.sent
    var onRetry: () -> Void = { }

    private var status: String {
        switch state {
        case .sent: return FeaturamaDateFormat.time(createdAt, languageCode: strings.languageCode)
        case .sending: return strings.sending
        case .failed: return strings.sendFailed
        }
    }

    var body: some View {
        HStack(spacing: 0) {
            if isUser { Spacer(minLength: 48) }
            VStack(alignment: isUser ? .trailing : .leading, spacing: 4) {
                if !images.isEmpty {
                    ImageGridView(theme: theme, strings: strings, images: images)
                }
                if !content.isEmpty { bubble }
                if state == .failed {
                    Button(action: onRetry) {
                        Label(status, systemImage: "exclamationmark.circle.fill")
                            .scaledFont(12, .medium)
                            .foregroundColor(.red)
                            .multilineTextAlignment(.trailing)
                            .frame(minHeight: 32)
                            .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                } else {
                    Text(status)
                        .scaledFont(12)
                        .foregroundColor(theme.textSecondary)
                        // Read as part of the bubble unless there is none.
                        .accessibilityHidden(!content.isEmpty)
                }
            }
            if !isUser { Spacer(minLength: 48) }
        }
    }

    private var bubble: some View {
        Text(Self.linked(content))
            .scaledFont(16)
            .foregroundColor(isUser ? theme.accentForeground : theme.text)
            .tint(isUser ? theme.accentForeground : theme.accent)
            #if os(iOS) || os(macOS) || os(visionOS)
            .textSelection(.enabled)
            #endif
            .padding(.horizontal, 14)
            .padding(.vertical, 10)
            .background(RoundedRectangle(cornerRadius: 18).fill(isUser ? theme.accent : theme.card))
            .contentShape(RoundedRectangle(cornerRadius: 18))
            .onTapGesture { if state == .failed { onRetry() } }
            .accessibilityLabel("\(isUser ? strings.youBadge : strings.developerBadge): \(content), \(status)")
    }

    /// Makes web and mail addresses tappable. The text is never read as Markdown.
    private static func linked(_ content: String) -> AttributedString {
        var text = AttributedString(content)
        #if !os(watchOS)
        let detector = try? NSDataDetector(types: NSTextCheckingResult.CheckingType.link.rawValue)
        for match in detector?.matches(in: content, range: NSRange(content.startIndex..., in: content)) ?? [] {
            guard let url = match.url, let range = Range(match.range, in: content),
                  let lower = AttributedString.Index(range.lowerBound, within: text),
                  let upper = AttributedString.Index(range.upperBound, within: text) else { continue }
            text[lower..<upper].link = url
            text[lower..<upper].underlineStyle = .single
        }
        #endif
        return text
    }
}
