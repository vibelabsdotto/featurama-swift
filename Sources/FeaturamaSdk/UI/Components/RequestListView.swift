import SwiftUI

struct FeaturamaRequestListView<Header: View>: View {
    let theme: FeaturamaTheme
    let strings: FeaturamaStrings
    let items: [FeatureRequest]?
    let isLoading: Bool
    let error: String?
    let votingIds: Set<String>
    let onToggleVote: (String) -> Void
    let onRequestPress: (FeatureRequest) -> Void
    let onRefresh: () async -> Void
    let hasNextPage: Bool
    let onLoadMore: () async -> Void
    /// First element of the list, also above the empty state. Not shown while loading or after an error.
    let header: Header

    var body: some View {
        if isLoading && items == nil {
            Spacer()
            ProgressView()
                .tint(theme.accent)
            Spacer()
        } else if error != nil, items?.isEmpty != false {
            Spacer()
            VStack(spacing: 16) {
                Text(strings.error)
                    .scaledFont(16, .medium)
                    .foregroundColor(theme.textSecondary)
                Button {
                    Task { await onRefresh() }
                } label: {
                    Text(strings.retry)
                        .foregroundColor(theme.accentForeground)
                        .padding(.vertical, 10)
                        .padding(.horizontal, 24)
                        .background(RoundedRectangle(cornerRadius: 8).fill(theme.accent))
                }
                .buttonStyle(.plain)
            }
            Spacer()
        } else if let items = items, items.isEmpty && !isLoading {
            // Scrolls only if the card and large text need more room.
            ViewThatFits(in: .vertical) {
                emptyState
                ScrollView { emptyState.padding(.bottom, 40) }
            }
        } else if let items = items, !items.isEmpty {
            ScrollView {
                LazyVStack(spacing: 12) {
                    header
                    if let error {
                        Text(error).foregroundColor(.red)
                        Button(strings.retry) { Task { await onRefresh() } }
                    }
                    ForEach(items) { request in
                        RequestCardView(
                            theme: theme,
                            strings: strings,
                            request: request,
                            isVoting: votingIds.contains(request.id),
                            onToggleVote: { onToggleVote(request.id) },
                            onPress: { onRequestPress(request) }
                        )
                    }
                    if hasNextPage {
                        Button(strings.loadMore) { Task { await onLoadMore() } }
                            .disabled(isLoading)
                    }
                }
                .padding(.horizontal, 16)
                .padding(.bottom, 40)
            }
            .refreshable {
                await onRefresh()
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 0) {
            header
            Spacer(minLength: 24)
            VStack(spacing: 8) {
                Text(strings.empty)
                    .scaledFont(16, .medium)
                    .foregroundColor(theme.textSecondary)
                Text(strings.emptyHint)
                    .scaledFont(14)
                    .foregroundColor(theme.textSecondary)
            }
            .multilineTextAlignment(.center)
            Spacer(minLength: 24)
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 16)
    }
}
