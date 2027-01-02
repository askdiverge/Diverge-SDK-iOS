//
//  VisitorChatView.swift
//  AIConversation
//

import SwiftUI

/// Shows the chat for the current visitor, and starts a new one in its place when the host says the
/// visitor changed.
///
/// A host's `navigationDestination(isPresented:)` builds this view again each time the chat updates the
/// host's navigation bar. Two views of the same session and bar owner are equal, so the chat on screen
/// stays as it is and the bar settles. A session has one configuration for life, so the closures of equal
/// views do the same. `openURL` is set in here because an environment value set around the view reaches
/// the chat past that comparison.
struct VisitorChatView: View {

    let session: VisitorSession
    let navigationBarOwner: AIChat.NavigationBarOwner
    let openURL: OpenURLAction
    let makeChat: @MainActor (VisitorSession.Visitor) -> ChatView

    var body: some View {
        let visitor = self.session.visitor
        self.makeChat(visitor)
            .id(visitor.id)
            .environment(\.openURL, self.openURL)
    }
}

// MARK: - Equatable

extension VisitorChatView: @MainActor Equatable {
    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.session === rhs.session && lhs.navigationBarOwner == rhs.navigationBarOwner
    }
}
