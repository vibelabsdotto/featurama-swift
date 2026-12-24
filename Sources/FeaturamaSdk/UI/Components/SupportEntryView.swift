import SwiftUI

/// Entry to the support chat on the board, separate from feature requests
struct SupportEntryView: View {
    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    let unreadCount: Int
    let onPress: () -> Void

    var body: some View {
        Button(action: onPress) {
            HStack(spacing: 10) {
                Image(systemName: "bubble.left.and.bubble.right.fill")
                    .scaledFont(15)
                    .foregroundColor(theme.accent)
                Text(strings.supportEntry)
                    .scaledFont(15, .medium)
                    .foregroundColor(theme.text)
                    .multilineTextAlignment(.leading)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if unreadCount > 0 {
                    Text(unreadCount > 99 ? "99+" : "\(unreadCount)")
                        .scaledFont(13, .bold)
                        .foregroundColor(.white)
                        .padding(.horizontal, 7)
                        .padding(.vertical, 2)
                        .background(Capsule().fill(.red))
                }
                Image(systemName: "chevron.right")
                    .scaledFont(13, .semibold)
                    .foregroundColor(theme.textSecondary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 8)
            .frame(minHeight: 44)
            .background(RoundedRectangle(cornerRadius: 12).fill(theme.card))
            .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.border, lineWidth: 1))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(strings.supportEntry)
        .accessibilityValue(
            unreadCount > 0 ? strings.supportUnread.replacingOccurrences(of: "{count}", with: "\(unreadCount)") : ""
        )
        .padding(.horizontal, 16)
        .padding(.top, 12)
    }
}
