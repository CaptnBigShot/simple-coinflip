import Foundation

/// What a match screen is showing. The Messages extension works this out from
/// its conversation; the debug harness fakes one.
struct MessagesScreen: Equatable {
    enum Content: Equatable {
        /// The compact drawer: the quick-flip coin and a way to start a match.
        case quickFlip
        /// The form for a new match.
        case composer
        /// A match from a bubble that was tapped.
        case match(CoinflipMatch)
        /// A bubble that couldn't be read.
        case unreadable(MatchLinkError)
    }

    var content: Content
    /// The local participant's ID in this conversation.
    var me: UUID
    /// Everyone in the conversation, `me` first: the participants of a new match.
    var participants: [UUID]
    /// Changes whenever a different match is opened, so the match screen
    /// starts afresh rather than keeping the last one's state.
    var openCount = 0
}

extension MessagesScreen.Content {
    /// What opening a match's bubble shows, and whether the match screen
    /// starts afresh.
    ///
    /// Opening the match that's already showing, from the same session,
    /// keeps its screen. On an iPhone, Messages selects the bubble the
    /// extension has just sent, which is that match: starting afresh would
    /// land a coin that's still in the air.
    ///
    /// - Parameters:
    ///   - opened: the match read from the bubble.
    ///   - isOpenSession: whether the bubble is in the open match's session.
    ///   - showing: what the expanded view shows now.
    static func opening(
        _ opened: Result<CoinflipMatch, MatchLinkError>, isOpenSession: Bool, showing: Self
    ) -> (content: Self, startsAfresh: Bool) {
        switch (opened, showing) {
        case (.success(let match), .match(let shown)) where isOpenSession:
            // A session's flips only add rounds: never go back to an older bubble.
            (.match(match.rounds.count < shown.rounds.count ? shown : match), false)
        case (.success(let match), _):
            (.match(match), true)
        case (.failure(let error), _):
            (.unreadable(error), true)
        }
    }
}

/// How a match message relates to the ones before it.
enum MatchSendKind: Equatable, Sendable {
    /// A quick flip: a message of its own.
    case quickFlip
    /// The first message of a match from the composer. The host closes the
    /// extension once it's sent.
    case newMatch
    /// The first message of a rematch. The host opens it once it's sent.
    case rematch
    /// The next message of the open match: a flip or a skipped turn.
    case update
}

/// What the match screens ask of their host: the Messages extension, or the
/// debug harness in the app.
struct MatchActions {
    /// Sends `match`. Throws if the message wasn't sent, so the screen can
    /// offer to send the same match again: never a new flip.
    var send: @MainActor (_ match: CoinflipMatch, _ kind: MatchSendKind) async throws -> Void
    /// Shows the composer, expanded.
    var compose: @MainActor () -> Void
    /// Leaves the composer or match: back to the compact drawer.
    var close: @MainActor () -> Void
}

// Not only in Debug: Release builds compile the #Preview blocks that use it.
extension MatchActions {
    /// Does nothing: for previews.
    @MainActor static let preview = MatchActions(send: { _, _ in }, compose: {}, close: {})
}
