import SwiftUI

struct ShippedReviewCardView: View {
    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    let shipped: ShippedReview.Shipped
    let storeURL: URL
    let onPress: () -> Void
    let onDismiss: () -> Void

    @Environment(\.openURL) private var openURL
    @State private var openFailed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 8) {
                Button(action: onPress) {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(shipped.isOwn ? strings.shippedTitleOwn : strings.shippedTitleVoted)
                            .scaledFont(16, .semibold)
                            .foregroundColor(theme.text)
                        Text(strings.shippedBody.replacingOccurrences(of: "{title}", with: shipped.request.title))
                            .scaledFont(13)
                            .foregroundColor(theme.textSecondary)
                            .lineLimit(2)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Button(action: onDismiss) {
                    Image(systemName: "xmark")
                        .scaledFont(13, .semibold)
                        .foregroundColor(theme.textSecondary)
                        .frame(width: 28, height: 28)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(strings.dismiss)
            }

            Button {
                openFailed = false
                #if os(watchOS)
                openURL(storeURL)
                #else
                openURL(storeURL) { accepted in openFailed = !accepted }
                #endif
            } label: {
                Text(strings.rateApp)
                    .scaledFont(14, .semibold)
                    .foregroundColor(theme.accent)
                    .frame(minHeight: 44)
            }
            .buttonStyle(.plain)
            .accessibilityRemoveTraits(.isButton)
            .accessibilityAddTraits(.isLink)

            if openFailed {
                Text(strings.rateOpenError)
                    .scaledFont(13)
                    .foregroundColor(theme.text)
                    .padding(.bottom, 8)
            }
        }
        .padding(.horizontal, 14)
        .padding(.top, 14)
        .padding(.bottom, 4)
        .background(RoundedRectangle(cornerRadius: 12).fill(theme.accentLight))
        .overlay(RoundedRectangle(cornerRadius: 12).stroke(theme.borderAccent, lineWidth: 1))
    }
}
