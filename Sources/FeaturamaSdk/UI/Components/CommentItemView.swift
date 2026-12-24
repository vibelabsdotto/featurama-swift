import SwiftUI

struct CommentItemView: View {
    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    let comment: Comment
    let isVoting: Bool
    let onToggleVote: (String) -> Void

    private var displayName: String {
        comment.authorName ?? String(comment.authorIdentifier.prefix(8))
    }

    private var isDeveloper: Bool {
        comment.authorRole == .developer
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            // Header: author + developer badge + time
            HStack(spacing: 6) {
                Text(displayName)
                    .scaledFont(13, .semibold)
                    .foregroundColor(theme.text)

                if isDeveloper {
                    Text(strings.developerBadge)
                        .scaledFont(10, .bold)
                        .foregroundColor(theme.accentForeground)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 1)
                        .background(RoundedRectangle(cornerRadius: 4).fill(theme.accent))
                }

                Spacer()

                Text(FeaturamaDateFormat.short(comment.createdAt, languageCode: strings.languageCode))
                    .scaledFont(12)
                    .foregroundColor(theme.textSecondary)
            }

            // Content
            Text(comment.content)
                .scaledFont(14)
                .foregroundColor(theme.text)
                .lineSpacing(3)

            // Vote row
            Button(action: { onToggleVote(comment.id) }) {
                HStack(spacing: 4) {
                    if isVoting {
                        ProgressView()
                            .tint(theme.accent)
                    } else {
                        Image(systemName: "chevron.up")
                            .scaledFont(11, .semibold)
                            .foregroundColor(theme.textSecondary)
                        Text("\(comment.voteCount)")
                            .scaledFont(12, .semibold)
                            .foregroundColor(theme.textSecondary)
                    }
                }
            }
            .buttonStyle(.plain)
            .disabled(isVoting)
            .accessibilityLabel("\(strings.voteComment), \(comment.voteCount)")
            .padding(.top, 4)
        }
        .padding(.vertical, 12)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(theme.border)
                .frame(height: 0.5)
        }
    }
}
