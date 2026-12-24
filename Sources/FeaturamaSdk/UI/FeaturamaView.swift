import SwiftUI

/// A pre-built SwiftUI view for displaying and managing feature requests.
///
/// Uses the `FeaturamaSdk.shared` singleton internally. Make sure to call
/// `FeaturamaSdk.configure(apiKey:)` before using this view.
///
/// Example:
/// ```swift
/// FeaturamaView(
///     accentColor: .indigo,
///     onClose: { dismiss() }
/// )
/// ```
@MainActor
public struct FeaturamaView: View {
    private let accentColor: Color
    private let preferredColorScheme: ColorScheme?
    private let themeOverrides: FeaturamaThemeOverrides?
    private let onClose: (() -> Void)?
    private let strings: FeaturamaStrings
    private let submitterIdentifier: String?
    private let onRequestShipped: ((FeatureRequest) -> Void)?
    private let requestId: String?

    /// - Parameters:
    ///   - accentColor: Color of buttons, votes and the user's messages.
    ///   - colorScheme: Light or dark. Nil follows the system.
    ///   - theme: Single colors to replace.
    ///   - onClose: Called by the close button. Nil dismisses the view.
    ///   - strings: Texts, by default in the device language.
    ///   - submitterIdentifier: Your user ID. Nil uses the one from `FeaturamaSdk.identify`, else a device ID.
    ///   - onRequestShipped: Called once when a request this device submitted or voted for
    ///     has moved to Done since the last board visit. Use it to call `requestReview` yourself.
    ///   - requestId: Opens this request first, for example after a tap on a notification.
    public init(
        accentColor: Color = .blue,
        colorScheme: ColorScheme? = nil,
        theme: FeaturamaThemeOverrides? = nil,
        onClose: (() -> Void)? = nil,
        strings: FeaturamaStrings = .localized(),
        submitterIdentifier: String? = nil,
        onRequestShipped: ((FeatureRequest) -> Void)? = nil,
        requestId: String? = nil
    ) {
        self.accentColor = accentColor
        self.preferredColorScheme = colorScheme
        self.themeOverrides = theme
        self.onClose = onClose
        self.strings = strings
        self.submitterIdentifier = submitterIdentifier
        self.onRequestShipped = onRequestShipped
        self.requestId = requestId
        _isOpeningRequest = State(initialValue: requestId != nil)
    }

    @Environment(\.colorScheme) private var systemColorScheme
    @Environment(\.dismiss) private var dismiss
    @State private var activeFilter = "new"
    @State private var isAdding = false
    @State private var editingRequest: FeatureRequest?
    @State private var actionError: String?
    @State private var commentsError: String?
    @State private var page = 0
    @State private var hasNextPage = false
    @State private var loadGeneration = UUID()
    @State private var items: [FeatureRequest]? = nil
    @State private var isLoading = false
    @State private var error: String? = nil
    @State private var votingIds: Set<String> = []

    // Config
    @State private var config: ProjectConfig? = nil
    @State private var shipped: ShippedReview.Shipped? = nil
    @State private var didNotifyShipped = false

    // Support chat
    @StateObject private var support = SupportChatModel.current()
    @State private var showsSupport = false

    // Detail view state
    @State private var isOpeningRequest: Bool
    @State private var selectedRequest: FeatureRequest? = nil
    @State private var comments: [Comment] = []
    @State private var isLoadingComments = false
    @State private var isSubmittingComment = false
    @State private var commentVotingIds: Set<String> = []

    private var effectiveColorScheme: ColorScheme {
        preferredColorScheme ?? systemColorScheme
    }

    private var theme: FeaturamaTheme {
        ThemeFactory.create(accentColor: accentColor, colorScheme: effectiveColorScheme)
            .applying(themeOverrides)
    }

    private var voterId: String {
        UserIdentity.resolve(submitterIdentifier)
    }

    private var isSupportEnabled: Bool {
        config?.support?.enabled == true
    }

    private var showBranding: Bool {
        config?.branding.showBranding ?? true
    }

    private var emailCollection: ProjectConfig.EmailCollection {
        config?.emailCollection ?? .none
    }

    private var storeURL: URL? {
        ShippedReview.storeURL(config?.reviewLinks)
    }

    @ViewBuilder
    private var shippedCard: some View {
        if let shipped, let storeURL {
            ShippedReviewCardView(
                theme: theme,
                strings: strings,
                shipped: shipped,
                storeURL: storeURL,
                onPress: { handleRequestPress(shipped.request) },
                onDismiss: { self.shipped = nil }
            )
            .onAppear { notifyShipped(shipped.request) }
        }
    }

    public var body: some View {
        ZStack {
            theme.background.ignoresSafeArea()

            if showsSupport {
                SupportChatView(
                    theme: theme,
                    strings: strings,
                    submitterIdentifier: submitterIdentifier,
                    isBack: true,
                    onClose: { showsSupport = false }
                )
            } else if isOpeningRequest {
                ProgressView().tint(theme.accent)
            } else if let editing = editingRequest {
                CreateRequestFormView(
                    theme: theme, strings: strings, emailCollection: .none,
                    onSubmit: { title, description, _, _ in
                        let updated = try await FeaturamaSdk.updateRequest(
                            id: editing.id,
                            updateRequest: UpdateFeatureRequest(title: title, description: description, submitterIdentifier: voterId)
                        )
                        selectedRequest = updated.withVotingState(editing.hasVoted)
                        editingRequest = nil
                        await loadData()
                    },
                    request: editing,
                    onCancel: { editingRequest = nil }
                )
            } else if let selected = selectedRequest {
                // Detail view
                RequestDetailView(
                    theme: theme,
                    strings: strings,
                    request: selected,
                    comments: comments,
                    isLoadingComments: isLoadingComments,
                    isSubmittingComment: isSubmittingComment,
                    isVotingRequest: votingIds.contains(selected.id),
                    commentVotingIds: commentVotingIds,
                    onBack: handleBack,
                    onToggleRequestVote: { handleToggleVoteInDetail() },
                    onToggleCommentVote: handleToggleCommentVote,
                    onAddComment: handleAddComment,
                    isOwner: selected.submitterIdentifier == voterId,
                    commentsError: commentsError,
                    onRetryComments: { Task { await loadComments(selected.id) } },
                    onEdit: { editingRequest = selected }
                )
            } else if isAdding {
                // Create request form (full screen)
                CreateRequestFormView(
                    theme: theme,
                    strings: strings,
                    emailCollection: emailCollection,
                    onSubmit: { title, desc, email, attachmentIds in
                        let req = CreateFeatureRequest(
                            title: title,
                            description: desc,
                            submitterIdentifier: voterId,
                            email: email,
                            attachmentIds: attachmentIds.isEmpty ? nil : attachmentIds
                        )
                        _ = try await FeaturamaSdk.createRequest(req)
                        isAdding = false
                        activeFilter = "new"
                        await loadData()
                    },
                    uploads: config?.uploads,
                    onCancel: { isAdding = false }
                )
            } else {
                // List view
                VStack(spacing: 0) {
                    HeaderView(
                        theme: theme,
                        strings: strings,
                        onClose: onClose ?? { dismiss() }
                    )

                    if isSupportEnabled {
                        SupportEntryView(
                            theme: theme,
                            strings: strings,
                            unreadCount: support.unreadCount,
                            onPress: { showsSupport = true }
                        )
                    }

                    FilterTabsView(
                        theme: theme,
                        strings: strings,
                        activeFilter: $activeFilter
                    )

                    Spacer().frame(height: 12)

                    FeaturamaRequestListView(
                        theme: theme,
                        strings: strings,
                        items: items,
                        isLoading: isLoading,
                        error: error,
                        votingIds: votingIds,
                        onToggleVote: { requestId in
                            guard !votingIds.contains(requestId) else { return }
                            votingIds.insert(requestId)
                            Task {
                                defer { votingIds.remove(requestId) }
                                do {
                                    _ = try await FeaturamaSdk.toggleVote(requestId: requestId, voterIdentifier: voterId)
                                    await loadData()
                                } catch { actionError = strings.message(for: error) }
                            }
                        },
                        onRequestPress: { request in
                            handleRequestPress(request)
                        },
                        onRefresh: { await loadData() },
                        hasNextPage: hasNextPage,
                        onLoadMore: { await loadData(append: true) },
                        header: shippedCard
                    )
                }
                .overlay(alignment: .bottom) {
                    ZStack(alignment: .bottom) {
                        if showBranding {
                            BrandingView(theme: theme)
                        }

                        HStack {
                            Spacer()
                            FabView(theme: theme, onPress: {
                                Task {
                                    do {
                                        config = try await FeaturamaSdk.getConfig()
                                        isAdding = true
                                    } catch { actionError = strings.message(for: error) }
                                }
                            })
                                .accessibilityLabel(strings.newRequest)
                                .padding(.trailing, 16)
                        }
                    }
                    .padding(.bottom, 4)
                }
            }
        }
        .environment(\.colorScheme, effectiveColorScheme)
        .modifier(NotificationHandler(
            accentColor: accentColor, colorScheme: preferredColorScheme, theme: themeOverrides,
            strings: strings, submitterIdentifier: submitterIdentifier, showsChat: showsSupport
        ))
        .task {
            if let requestId, isOpeningRequest { await openRequest(requestId) }
        }
        .task {
            do { config = try await FeaturamaSdk.getConfig() }
            catch { actionError = strings.message(for: error) }
            async let unread: Void = refreshUnreadCount()
            // Once per board visit. The card is optional, so failures stay silent.
            let canNotify = storeURL != nil || onRequestShipped != nil
            if let found = try? await ShippedReview.find(voterId: voterId, canNotify: canNotify) {
                shipped = found
                // With a store link, this waits until the card is on screen.
                if storeURL == nil { notifyShipped(found.request) }
            }
            await unread
        }
        .task(id: activeFilter) {
            if selectedRequest == nil {
                items = nil
                await loadData()
            }
        }
        .alert(strings.error, isPresented: Binding(
            get: { actionError != nil },
            set: { if !$0 { actionError = nil } }
        )) {
            Button(strings.dismiss, role: .cancel) { actionError = nil }
        } message: { Text(actionError ?? "") }
    }

    /// Uses up the 90 days. The card can appear several times per visit, for example after a tab change.
    private func notifyShipped(_ request: FeatureRequest) {
        guard !didNotifyShipped else { return }
        didNotifyShipped = true
        ShippedReview.markShown(request.id)
        onRequestShipped?(request)
    }

    // MARK: - Data Loading

    private func refreshUnreadCount() async {
        guard isSupportEnabled, !showsSupport else { return }
        await support.refresh(markRead: false)
    }

    private func loadData(append: Bool = false) async {
        if append && (isLoading || !hasNextPage) { return }
        let generation = UUID()
        loadGeneration = generation
        let filter = activeFilter
        let nextPage = append ? page + 1 : 1
        isLoading = true
        error = nil
        defer { if loadGeneration == generation { isLoading = false } }
        do {
            let response = try await FeaturamaSdk.getRequests(page: nextPage, pageSize: 50, filter: filter, submitterIdentifier: voterId)
            guard !Task.isCancelled, loadGeneration == generation, activeFilter == filter else { return }
            if append {
                let existingIds = Set((items ?? []).map(\.id))
                items = (items ?? []) + response.items.filter { !existingIds.contains($0.id) }
            } else { items = response.items }
            page = response.page
            hasNextPage = response.hasNextPage
        } catch {
            guard !Task.isCancelled, loadGeneration == generation else { return }
            self.error = strings.message(for: error)
        }
    }

    // MARK: - Detail View Handlers

    private func handleRequestPress(_ request: FeatureRequest) {
        selectedRequest = request
        comments = []
        commentsError = nil
        Task { await loadComments(request.id) }
    }

    /// The API has no endpoint for a single request, so look it up in the list.
    /// If it is not there, for example because it was declined, the board stays open.
    private func openRequest(_ id: String) async {
        defer { isOpeningRequest = false }
        for page in 1...5 {
            guard let response = try? await FeaturamaSdk.getRequests(
                page: page, pageSize: 100, submitterIdentifier: voterId
            ) else { return }
            if let request = response.items.first(where: { $0.id == id }) { return handleRequestPress(request) }
            if !response.hasNextPage { return }
        }
    }

    private func loadComments(_ requestId: String) async {
        guard selectedRequest?.id == requestId else { return }
        isLoadingComments = true
        commentsError = nil
        defer { if selectedRequest?.id == requestId { isLoadingComments = false } }
        do {
            let loaded = try await FeaturamaSdk.getComments(requestId: requestId)
            guard selectedRequest?.id == requestId else { return }
            comments = loaded
        } catch {
            guard selectedRequest?.id == requestId else { return }
            commentsError = strings.message(for: error)
        }
    }

    private func handleBack() {
        selectedRequest = nil
        comments = []
        Task { await loadData() }
    }

    private func handleToggleVoteInDetail() {
        guard let request = selectedRequest, request.isApproved, !votingIds.contains(request.id) else { return }
        votingIds.insert(request.id)
        Task {
            defer { votingIds.remove(request.id) }
            do {
                let updated = try await FeaturamaSdk.toggleVote(requestId: request.id, voterIdentifier: voterId)
                guard selectedRequest?.id == request.id else { return }
                selectedRequest = updated.withVotingState(updated.hasVoted, submitterIdentifier: request.submitterIdentifier)
            } catch { actionError = strings.message(for: error) }
        }
    }

    private func handleToggleCommentVote(_ commentId: String) {
        guard let request = selectedRequest else { return }
        guard !commentVotingIds.contains(commentId) else { return }
        commentVotingIds.insert(commentId)
        Task {
            defer { commentVotingIds.remove(commentId) }
            do {
                let updated = try await FeaturamaSdk.toggleCommentVote(
                requestId: request.id,
                commentId: commentId,
                voterIdentifier: voterId
                )
                guard selectedRequest?.id == request.id else { return }
                if let index = comments.firstIndex(where: { $0.id == commentId }) {
                    comments[index] = updated
                }
            } catch { actionError = strings.message(for: error) }
        }
    }

    private func handleAddComment(_ content: String) async throws {
        guard let request = selectedRequest, !isSubmittingComment else { return }
        isSubmittingComment = true
        defer { isSubmittingComment = false }
        let input = CreateCommentRequest(content: content, authorIdentifier: voterId)
        let comment = try await FeaturamaSdk.addComment(requestId: request.id, input: input)
        guard selectedRequest?.id == request.id else { return }
        comments.append(comment)
    }
}
