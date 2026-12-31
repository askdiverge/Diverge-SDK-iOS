//
//  VisitorSession.swift
//  AIConversation
//

import Foundation

/// The visitor a chat is talking to, and what the chat remembers about them between presentations.
///
/// ``AIChat`` holds it, because each presentation builds a new view model. It lives in memory for
/// as long as its holder: one `AIChat`, or the shared configuration for instances minted from it.
@MainActor
@Observable
final class VisitorSession {

    /// What belongs to one visitor. A replaced visitor's view model keeps the values it started
    /// with, so work it still has in flight cannot reach the visitor after them.
    @MainActor
    struct Visitor {
        /// Also the identity of the views the chat mints, so a view a host builds from another chat
        /// in the same place, or for the next visitor, starts its own session.
        let id = UUID()
        let ratingSession = RatingSession()
        let liveCards = LiveCards()
        let dismissedBanners = DismissedBanners()
        /// Metadata the host set, waiting for a session to send it to.
        let sessionMetadata = SessionMetadataQueue()
    }

    private(set) var visitor = Visitor()

    /// Starts over for another visitor. Metadata still waiting was set for the one who left, so it
    /// is dropped, and a patch on its way stops.
    func invalidate() {
        self.visitor.sessionMetadata.clear()
        self.visitor = Visitor()
    }

    /// `hook`, called only while the present visitor is the chat's. The host's hooks act for
    /// whoever is signed in, so work the old visitor left running, such as a reset waiting for a
    /// livechat session to close, would otherwise reset the new visitor's conversation.
    func whileCurrent<Value: Sendable>(
        _ hook: @escaping @Sendable () async throws -> Value
    ) -> @Sendable () async throws -> Value {
        let id = self.visitor.id
        return {
            guard await self.visitor.id == id else { throw CancellationError() }
            return try await hook()
        }
    }
}
