import Foundation

/// All texts of the Featurama UI.
///
/// Views use the device language. To change single texts, start from a translation:
///
/// ```swift
/// var strings = FeaturamaStrings.localized()
/// strings.title = "Wishlist"
/// ```
public struct FeaturamaStrings: Sendable {
    public var title: String
    public var filterNew: String
    public var filterPlanned: String
    public var filterInProgress: String
    public var filterDone: String
    public var titlePlaceholder: String
    public var descriptionPlaceholder: String
    public var submit: String
    public var cancel: String
    public var empty: String
    public var emptyHint: String
    public var error: String
    public var retry: String
    public var badgePlanned: String
    public var emailPlaceholder: String
    public var emailEncouragement: String
    public var emailRequired: String
    public var emailSkipTitle: String
    public var emailSkipMessage: String
    public var emailSkipConfirm: String
    public var emailInvalid: String
    public var comments: String
    public var commentsCount: String
    public var noComments: String
    public var noCommentsHint: String
    public var commentPlaceholder: String
    public var postComment: String
    public var developerBadge: String
    public var pendingReview: String
    public var newRequest: String
    public var editRequest: String
    public var loadMore: String
    public var shippedTitleOwn: String
    public var shippedTitleVoted: String
    /// `{title}` is replaced with the request title.
    public var shippedBody: String
    public var rateApp: String
    public var rateOpenError: String
    public var dismiss: String
    public var back: String
    public var badgeDeclined: String
    public var mutationError: String
    public var voteComment: String
    public var youBadge: String
    public var vote: String
    public var supportTitle: String
    public var supportEntry: String
    public var supportEmpty: String
    public var supportEmptyHint: String
    public var supportPlaceholder: String
    public var supportUnavailable: String
    /// `{count}` is replaced with the number of messages.
    public var supportUnread: String
    public var send: String
    public var sending: String
    public var sendFailed: String
    public var offline: String
    public var addImages: String
    public var removeImage: String
    public var image: String
    public var imageError: String
    /// Language code for dates, for example `de`.
    public var languageCode: String

    public init(
        title: String = "Feature Requests",
        filterNew: String = "New",
        filterPlanned: String = "Planned",
        filterInProgress: String = "In Progress",
        filterDone: String = "Done",
        titlePlaceholder: String = "Feature title",
        descriptionPlaceholder: String = "Describe the feature...",
        submit: String = "Submit",
        cancel: String = "Cancel",
        empty: String = "No feature requests yet",
        emptyHint: String = "Be the first to suggest a feature!",
        error: String = "Something went wrong",
        retry: String = "Retry",
        badgePlanned: String = "Planned",
        emailPlaceholder: String = "Your email address",
        emailEncouragement: String = "Add your email so we can follow up",
        emailRequired: String = "Email is required",
        emailSkipTitle: String = "Submit without email?",
        emailSkipMessage: String = "You haven't entered an email. We won't be able to follow up with you.",
        emailSkipConfirm: String = "Submit anyway",
        emailInvalid: String = "Please enter a valid email address",
        comments: String = "Comments",
        commentsCount: String = "{count} comments",
        noComments: String = "No comments yet",
        noCommentsHint: String = "Be the first to share your thoughts",
        commentPlaceholder: String = "Write a comment...",
        postComment: String = "Post",
        developerBadge: String = "Developer",
        pendingReview: String = "Pending Review",
        newRequest: String = "New Request",
        editRequest: String = "Edit Request",
        loadMore: String = "Load more",
        shippedTitleOwn: String = "Your idea is live",
        shippedTitleVoted: String = "An idea you voted for is live",
        shippedBody: String = "\"{title}\" is now in the app.",
        rateApp: String = "Rate the app",
        rateOpenError: String = "Couldn't open the store.",
        dismiss: String = "Close",
        back: String = "Back",
        badgeDeclined: String = "Declined",
        mutationError: String = "Could not save the change. Please check your connection and try again.",
        voteComment: String = "Vote for comment",
        youBadge: String = "You",
        vote: String = "Vote",
        supportTitle: String = "Support",
        supportEntry: String = "Ask a question or report a problem",
        supportEmpty: String = "How can we help?",
        supportEmptyHint: String = "Write to us. You will find our reply here.",
        supportPlaceholder: String = "Write a message...",
        supportUnavailable: String = "The support chat is not available right now.",
        supportUnread: String = "Unread messages: {count}",
        send: String = "Send",
        sending: String = "Sending...",
        sendFailed: String = "Not sent. Tap to retry.",
        offline: String = "No connection",
        addImages: String = "Add images",
        removeImage: String = "Remove image",
        image: String = "Image",
        imageError: String = "This image could not be added.",
        languageCode: String = "en"
    ) {
        self.title = title
        self.filterNew = filterNew
        self.filterPlanned = filterPlanned
        self.filterInProgress = filterInProgress
        self.filterDone = filterDone
        self.titlePlaceholder = titlePlaceholder
        self.descriptionPlaceholder = descriptionPlaceholder
        self.submit = submit
        self.cancel = cancel
        self.empty = empty
        self.emptyHint = emptyHint
        self.error = error
        self.retry = retry
        self.badgePlanned = badgePlanned
        self.emailPlaceholder = emailPlaceholder
        self.emailEncouragement = emailEncouragement
        self.emailRequired = emailRequired
        self.emailSkipTitle = emailSkipTitle
        self.emailSkipMessage = emailSkipMessage
        self.emailSkipConfirm = emailSkipConfirm
        self.emailInvalid = emailInvalid
        self.comments = comments
        self.commentsCount = commentsCount
        self.noComments = noComments
        self.noCommentsHint = noCommentsHint
        self.commentPlaceholder = commentPlaceholder
        self.postComment = postComment
        self.developerBadge = developerBadge
        self.pendingReview = pendingReview
        self.newRequest = newRequest
        self.editRequest = editRequest
        self.loadMore = loadMore
        self.shippedTitleOwn = shippedTitleOwn
        self.shippedTitleVoted = shippedTitleVoted
        self.shippedBody = shippedBody
        self.rateApp = rateApp
        self.rateOpenError = rateOpenError
        self.dismiss = dismiss
        self.back = back
        self.badgeDeclined = badgeDeclined
        self.mutationError = mutationError
        self.voteComment = voteComment
        self.youBadge = youBadge
        self.vote = vote
        self.supportTitle = supportTitle
        self.supportEntry = supportEntry
        self.supportEmpty = supportEmpty
        self.supportEmptyHint = supportEmptyHint
        self.supportPlaceholder = supportPlaceholder
        self.supportUnavailable = supportUnavailable
        self.supportUnread = supportUnread
        self.send = send
        self.sending = sending
        self.sendFailed = sendFailed
        self.offline = offline
        self.addImages = addImages
        self.removeImage = removeImage
        self.image = image
        self.imageError = imageError
        self.languageCode = languageCode
    }
}
