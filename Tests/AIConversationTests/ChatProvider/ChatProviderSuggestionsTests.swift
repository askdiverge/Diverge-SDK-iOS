//
//  ChatProviderSuggestionsTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversationEngine

/// How a `suggestions` part reaches the conversation: streamed card by card, replaced by its
/// authoritative part, and read back from history. Runs against ``MockChatService``.
@Suite("ChatProvider — suggestion cards")
struct ChatProviderSuggestionsTests {

    @Test("streamed suggestion cards show as they arrive")
    func streamedCardsPreview() async throws {
        let (provider, snapshots) = self.makeSUT(.init(sendEvents: [
            .delta(partId: "s", .suggestions(.start)),
            .delta(partId: "s", .suggestions(.appendSuggestion(Self.first))),
            .delta(partId: "s", .suggestions(.appendSuggestion(Self.second)))
        ]))
        var iterator = snapshots.makeAsyncIterator()

        try await provider.send("hi")

        let snapshot = await iterator.next()
        #expect(snapshot?.incoming.map(\.model) == [[.suggestions([Self.first, Self.second])]])
    }

    @Test("the authoritative suggestions part replaces the streamed cards")
    func partReplacesPreview() async throws {
        let (provider, snapshots) = self.makeSUT(.init(sendEvents: [
            .delta(partId: "s", .suggestions(.start)),
            .delta(partId: "s", .suggestions(.appendSuggestion(Self.first))),
            .part(.suggestions(Suggestions(partId: "s", suggestions: [Self.first, Self.second])))
        ]))
        var iterator = snapshots.makeAsyncIterator()

        try await provider.send("hi")

        let snapshot = await iterator.next()
        #expect(snapshot?.incoming.map(\.model) == [[.suggestions([Self.first, Self.second])]])
    }

    @Test("suggestion cards in history show as cards")
    func historyCards() async throws {
        let message = Message(
            messageId: "m",
            role: .assistant,
            agent: nil,
            parts: [.suggestions(Suggestions(partId: "s", suggestions: [Self.first]))],
            createdAt: "2026-01-01T00:00:00.000Z"
        )
        let (provider, snapshots) = self.makeSUT(.init(historyPages: [MessagePage(messages: [message], nextCursor: nil)]))
        var iterator = snapshots.makeAsyncIterator()

        try await provider.loadOlder()

        let snapshot = await iterator.next()
        #expect(snapshot?.incoming.map(\.model) == [[.suggestions([Self.first])]])
    }
}

// MARK: - Fixtures

private extension ChatProviderSuggestionsTests {

    static let first = card(1)
    static let second = card(2)

    static func card(_ number: Int) -> Suggestions.Card {
        Suggestions.Card(
            id: "outfit_\(number)",
            title: "Outfit \(number)",
            description: nil,
            imageUrl: URL(string: "https://cdn.example.com/outfits/outfit-\(number).jpg")!,
            promptText: "Show me outfit \(number)"
        )
    }

    func makeSUT(_ stub: MockChatService.Stub) -> (any ChatProviding, AsyncStream<ConversationSnapshot>) {
        let provider: any ChatProviding = ChatProvider(
            service: MockChatService(stub),
            pageContext: { nil },
            acceptsImageUploadPrompts: true,
            shownFeatures: Set(ClientProfile.allCases)
        )
        return (provider, provider.stream)
    }
}
