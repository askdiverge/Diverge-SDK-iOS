//
//  VisitorChatViewTests.swift
//  AIConversationTests
//

import SwiftUI
import Testing
@testable import AIConversation

@Suite("VisitorChatView — equality")
@MainActor
struct VisitorChatViewTests {

    @Test("a view built again for the same session is equal, whatever its closures")
    func sameSession() {
        let session = VisitorSession()

        #expect(Self.makeSUT(session: session) == Self.makeSUT(session: session))
    }

    @Test("a view of another session is not equal")
    func otherSession() {
        #expect(Self.makeSUT(session: VisitorSession()) != Self.makeSUT(session: VisitorSession()))
    }

    @Test("a view whose navigation bar has another owner is not equal")
    func otherNavigationBarOwner() {
        let session = VisitorSession()

        #expect(
            Self.makeSUT(session: session, navigationBarOwner: .host)
                != Self.makeSUT(session: session, navigationBarOwner: .chat)
        )
    }

    @Test("the host gets a view that SwiftUI compares, with nothing set around it")
    func hostViewIsCompared() {
        let chat = AIChat(.init(tokenProvider: { "" }, resetConversation: { "" }, deleteData: {}))

        #expect(chat.makeView(navigationBarOwner: .host) is EquatableView<VisitorChatView>)
    }

    private static func makeSUT(
        session: VisitorSession,
        navigationBarOwner: AIChat.NavigationBarOwner = .host
    ) -> VisitorChatView {
        VisitorChatView(
            session: session,
            navigationBarOwner: navigationBarOwner,
            openURL: OpenURLAction { _ in .handled },
            makeChat: { _ in fatalError("Comparing views builds no chat") }
        )
    }
}
