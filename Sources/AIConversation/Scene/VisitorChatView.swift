//
//  VisitorChatView.swift
//  AIConversation
//

import SwiftUI

/// Shows the chat for the current visitor, and starts a new one in its place when the host says the
/// visitor changed.
struct VisitorChatView: View {

    let session: VisitorSession
    let makeChat: @MainActor (VisitorSession.Visitor) -> ChatView

    var body: some View {
        let visitor = self.session.visitor
        self.makeChat(visitor).id(visitor.id)
    }
}
