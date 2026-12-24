import SwiftUI

struct RequestCardView: View {
    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    let request: FeatureRequest
    let isVoting: Bool
    let onToggleVote: () -> Void
    let onPress: () -> Void

    private var voteColor: Color {
        request.hasVoted ? theme.accent : theme.textSecondary
    }

    private var voteBg: Color {
        request.hasVoted ? theme.accentLight : theme.gray100
    }

    private var accessibilityText: String {
        var parts = [request.title]
        if !request.isApproved { parts.append(strings.pendingReview) }
        if request.isApproved, request.status == .roadmap { parts.append(strings.badgePlanned) }
        parts.append("\(strings.vote): \(request.voteCount)")
        parts.append(strings.commentsCount.replacingOccurrences(of: "{count}", with: "\(request.commentCount)"))
        return parts.joined(separator: ", ")
    }

    var body: some View {
        Button(action: onPress) {
            HStack(alignment: .top, spacing: 12) {
                // Vote button
                Button(action: onToggleVote) {
                    VStack(spacing: 2) {
                        if isVoting {
                            ProgressView()
                                .tint(voteColor)
                        } else {
                            Image(systemName: "chevron.up")
                                .scaledFont(16, .bold)
                                .foregroundColor(voteColor)
                            Text("\(request.voteCount)")
                                .scaledFont(14, .bold)
                                .foregroundColor(voteColor)
                        }
                    }
                    .frame(minWidth: 48)
                    .padding(.vertical, 8)
                    .padding(.horizontal, 12)
                    .background(RoundedRectangle(cornerRadius: 8).fill(voteBg))
                }
                .buttonStyle(.plain)
                .disabled(isVoting || !request.isApproved)

                // Content
                VStack(alignment: .leading, spacing: 4) {
                    Text(request.title)
                        .scaledFont(16, .semibold)
                        .foregroundColor(theme.text)
                        .lineLimit(2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .padding(.trailing, 28)

                    if !request.isApproved {
                        Text(strings.pendingReview)
                            .scaledFont(11, .semibold)
                            .foregroundColor(theme.warningText)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(theme.warningLight)
                            )
                    } else if request.status == .roadmap {
                        Text(strings.badgePlanned)
                            .scaledFont(11, .semibold)
                            .foregroundColor(theme.accent)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 2)
                            .background(
                                RoundedRectangle(cornerRadius: 6)
                                    .fill(theme.accentLight)
                            )
                    }

                    if !request.description.isEmpty {
                        Text(request.description)
                            .scaledFont(13)
                            .foregroundColor(theme.textSecondary)
                            .lineLimit(2)
                            .lineSpacing(2)
                    }
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(14)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(theme.card)
                    .overlay(
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(request.isApproved ? theme.border : theme.warning, lineWidth: 1)
                    )
            )
            .overlay(alignment: .topTrailing) {
                // Comment bubble
                ZStack {
                    Image(systemName: "bubble.right")
                        .scaledFont(30)
                        .foregroundColor(theme.accent)
                    Text("\(request.commentCount)")
                        .scaledFont(13, .bold)
                        .foregroundColor(theme.accent)
                        .offset(y: -3)
                }
                .offset(x: -8, y: 8)
            }
        }
        .buttonStyle(.plain)
        .opacity(request.isApproved ? 1 : 0.85)
        // VoiceOver reads the card as one element, so voting is an action on it.
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(accessibilityText)
        .accessibilityAddTraits(.isButton)
        .accessibilityAction { onPress() }
        .accessibilityAction(named: strings.vote) {
            if request.isApproved, !isVoting { onToggleVote() }
        }
    }
}
