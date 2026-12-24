import SwiftUI

struct RequestDetailView: View {
    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    let request: FeatureRequest
    let comments: [Comment]
    let isLoadingComments: Bool
    let isSubmittingComment: Bool
    let isVotingRequest: Bool
    let commentVotingIds: Set<String>
    let onBack: () -> Void
    let onToggleRequestVote: () -> Void
    let onToggleCommentVote: (String) -> Void
    let onAddComment: (String) async throws -> Void
    let isOwner: Bool
    let commentsError: String?
    let onRetryComments: () -> Void
    let onEdit: () -> Void

    private var statusLabel: String {
        switch request.status {
        case .requested: return strings.filterNew
        case .roadmap: return strings.badgePlanned
        case .inProgress: return strings.filterInProgress
        case .done: return strings.filterDone
        case .declined: return strings.badgeDeclined
        }
    }

    private var voteColor: Color {
        request.hasVoted ? theme.accent : theme.textSecondary
    }

    private var voteBg: Color {
        request.hasVoted ? theme.accentLight : theme.gray100
    }

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack(spacing: 8) {
                Button(action: onBack) {
                    Image(systemName: "chevron.left")
                        .scaledFont(17, .semibold)
                        .foregroundColor(theme.text)
                }
                .frame(width: 44, height: 44)
                .buttonStyle(.plain)
                .accessibilityLabel(strings.back)

                Text(request.title)
                    .scaledFont(17, .semibold)
                    .foregroundColor(theme.text)
                    .lineLimit(1)
                    .accessibilityAddTraits(.isHeader)
                    .frame(maxWidth: .infinity)

                if isOwner {
                    Button(action: onEdit) {
                        Image(systemName: "pencil")
                    }
                    .frame(width: 44, height: 44)
                    .accessibilityLabel(strings.editRequest)
                } else {
                    Color.clear.frame(width: 44, height: 44)
                }
            }
            .padding(.horizontal, 16)
            .padding(.bottom, 8)
            .padding(.top, 8)
            .overlay(alignment: .bottom) {
                Rectangle().fill(theme.border).frame(height: 0.5)
            }

            // Content
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    // Title
                    Text(request.title)
                        .scaledFont(20, .bold)
                        .foregroundColor(theme.text)
                        .padding(.bottom, 8)

                    // Badge row
                    HStack(spacing: 8) {
                        Text(statusLabel)
                            .scaledFont(12, .semibold)
                            .foregroundColor(theme.accent)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 6).fill(theme.accentLight))

                        if !request.isApproved {
                            Text(strings.pendingReview)
                                .scaledFont(12, .semibold)
                                .foregroundColor(theme.warningText)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 3)
                                .background(RoundedRectangle(cornerRadius: 6).fill(theme.warningLight))
                        }
                    }
                    .padding(.bottom, 12)

                    // Description
                    if !request.description.isEmpty {
                        Text(request.description)
                            .scaledFont(15)
                            .foregroundColor(theme.textSecondary)
                            .lineSpacing(4)
                            .padding(.bottom, 16)
                    }

                    if !request.attachments.isEmpty {
                        ImageGridView(
                            theme: theme, strings: strings, images: request.attachments.map(DisplayImage.remote)
                        )
                        .padding(.bottom, 16)
                    }

                    // Vote button
                    Button(action: onToggleRequestVote) {
                        HStack(spacing: 6) {
                            if isVotingRequest {
                                ProgressView()
                                    .tint(voteColor)
                            } else {
                                Image(systemName: "chevron.up")
                                    .scaledFont(14, .bold)
                                    .foregroundColor(voteColor)
                                Text("\(request.voteCount)")
                                    .scaledFont(15, .bold)
                                    .foregroundColor(voteColor)
                            }
                        }
                        .padding(.vertical, 8)
                        .padding(.horizontal, 14)
                        .background(RoundedRectangle(cornerRadius: 8).fill(voteBg))
                    }
                    .buttonStyle(.plain)
                    .disabled(isVotingRequest || !request.isApproved)
                    .accessibilityLabel("\(strings.vote), \(request.voteCount)")
                    .accessibilityAddTraits(request.hasVoted ? .isSelected : [])

                    // Divider
                    Rectangle()
                        .fill(theme.border)
                        .frame(height: 1)
                        .padding(.vertical, 20)

                    // Comments section
                    Text("\(strings.comments) (\(comments.count))")
                        .scaledFont(16, .semibold)
                        .foregroundColor(theme.text)
                        .padding(.bottom, 12)

                    if isLoadingComments {
                        HStack {
                            Spacer()
                            ProgressView().tint(theme.accent)
                            Spacer()
                        }
                        .padding(.top, 16)
                    } else if let commentsError {
                        Text(commentsError).foregroundColor(.red)
                        Button(strings.retry, action: onRetryComments)
                    } else if comments.isEmpty {
                        VStack(spacing: 4) {
                            Text(strings.noComments)
                                .scaledFont(14, .medium)
                                .foregroundColor(theme.textSecondary)
                            Text(strings.noCommentsHint)
                                .scaledFont(13)
                                .foregroundColor(theme.textSecondary)
                        }
                        .multilineTextAlignment(.center)
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 24)
                    } else {
                        ForEach(comments) { comment in
                            CommentItemView(
                                theme: theme,
                                strings: strings,
                                comment: comment,
                                isVoting: commentVotingIds.contains(comment.id),
                                onToggleVote: onToggleCommentVote
                            )
                        }
                    }
                }
                .padding(16)
                .padding(.bottom, 24)
            }
            .dismissesKeyboardOnScroll()
            .onTapGesture {
                #if canImport(UIKit) && !os(watchOS)
                UIApplication.shared.sendAction(#selector(UIResponder.resignFirstResponder), to: nil, from: nil, for: nil)
                #endif
            }

            // Add comment form
            if request.isApproved || isOwner {
                AddCommentFormView(
                    theme: theme,
                    strings: strings,
                    isSubmitting: isSubmittingComment,
                    onSubmit: onAddComment
                )
            }
        }
    }
}
