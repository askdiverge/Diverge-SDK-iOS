//
//  ChatProviderFeatureTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversationEngine

/// The responses `ChatProvider` shows for the features a host switched off, over
/// `MockChatService`; no server is involved.
@Suite("ChatProvider — host features")
struct ChatProviderFeatureTests {

    @Test("without customer service, history leaves out forms, handover and photo requests")
    func historyWithoutCustomerService() async throws {
        let form = ShowContactForm(partId: "p_form", fields: [])
        let sut = self.makeSUT(
            history: [
                Self.textPart("hello"),
                .showContactForm(form),
                .requestHumanAgent(RequestHumanAgent(partId: "p_human")),
                try Self.uploadMarkerPart()
            ],
            shownFeatures: [.productRecommendation]
        )

        try await sut.loadOlder()

        var snapshots = sut.stream.makeAsyncIterator()
        let snapshot = await snapshots.next()
        #expect(snapshot?.incoming.map(\.model) == [[.text(AttributedString("hello"))]])
    }

    @Test("without product recommendation, history leaves out product cards")
    func historyWithoutProductRecommendation() async throws {
        let sut = self.makeSUT(
            history: [Self.textPart("hello"), try Self.productsPart()],
            shownFeatures: [.customerService]
        )

        try await sut.loadOlder()

        var snapshots = sut.stream.makeAsyncIterator()
        let snapshot = await snapshots.next()
        #expect(snapshot?.incoming.map(\.model) == [[.text(AttributedString("hello"))]])
    }

    @Test("with every feature, history keeps product cards and customer service")
    func historyWithEveryFeature() async throws {
        let products = try Self.productsPart()
        let sut = self.makeSUT(
            history: [products, .requestHumanAgent(RequestHumanAgent(partId: "p_human"))],
            shownFeatures: Set(ClientProfile.allCases)
        )

        try await sut.loadOlder()

        var snapshots = sut.stream.makeAsyncIterator()
        let snapshot = await snapshots.next()
        #expect(snapshot?.incoming.map(\.model) == [[
            .products([try Self.card()]),
            .requestHumanAgent(RequestHumanAgent(partId: "p_human"))
        ]])
    }

    @Test("without product recommendation, product cards still streaming stay off screen")
    func streamedProductsWithoutProductRecommendation() async throws {
        let sut = self.makeSUT(
            sending: [
                .delta(partId: "pr_1", .products(.start)),
                .delta(partId: "pr_1", .products(.appendProduct(try Self.card())))
            ],
            shownFeatures: [.customerService]
        )
        var snapshots = sut.stream.makeAsyncIterator()

        try await sut.send("hi")

        let snapshot = await snapshots.next()
        #expect(snapshot?.incoming.flatMap(\.model).contains { $0.feature != nil } == false)
    }

    @Test("without customer service, streamed form, handover and photo request parts are left out")
    func streamedCustomerServiceWithoutCustomerService() async throws {
        let form = ShowContactForm(partId: "p_form", fields: [])
        let sut = self.makeSUT(
            sending: [
                .part(Self.textPart("hello")),
                .part(.showContactForm(form)),
                .part(.requestHumanAgent(RequestHumanAgent(partId: "p_human"))),
                .part(try Self.uploadMarkerPart())
            ],
            shownFeatures: [.productRecommendation]
        )
        var snapshots = sut.stream.makeAsyncIterator()

        try await sut.send("hi")

        let snapshot = await snapshots.next()
        #expect(snapshot?.incoming.last?.model == [.text(AttributedString("hello"))])
    }

    @Test("without customer service, a livechat message keeps its text and leaves out the handover card")
    func livechatMessageWithoutCustomerService() async throws {
        let sut = self.makeSUT(history: [], shownFeatures: [.productRecommendation])
        var snapshots = sut.stream.makeAsyncIterator()

        await sut.appendLivechat([
            LivechatMessage(
                messageId: "a_1",
                role: .assistant,
                agent: nil,
                parts: [Self.textPart("hello"), .requestHumanAgent(RequestHumanAgent(partId: "p_human"))],
                createdAt: "2026-01-01T00:00:00Z",
                sequenceNumber: 1
            )
        ])

        let snapshot = await snapshots.next()
        #expect(snapshot?.incoming.map(\.model) == [[.text(AttributedString("hello"))]])
    }

    // MARK: - SUT

    private func makeSUT(history parts: [Part], shownFeatures: Set<ClientProfile>) -> any ChatProviding {
        let message = Message(
            messageId: "m",
            role: .assistant,
            agent: nil,
            parts: parts,
            createdAt: "2026-01-01T00:00:00Z"
        )
        let mock = MockChatService(.init(historyPages: [MessagePage(messages: [message], nextCursor: nil)]))
        return ChatProvider(
            service: mock,
            pageContext: { nil },
            acceptsImageUploadPrompts: true,
            shownFeatures: shownFeatures
        )
    }

    private func makeSUT(sending events: [StreamEvent], shownFeatures: Set<ClientProfile>) -> any ChatProviding {
        ChatProvider(
            service: MockChatService(.init(sendEvents: events)),
            pageContext: { nil },
            acceptsImageUploadPrompts: true,
            shownFeatures: shownFeatures
        )
    }
}

// MARK: - Fixtures

private extension ChatProviderFeatureTests {

    static let cardJSON = #"""
    {
      "id": "sku_1",
      "title": "Shirt",
      "image_url": "https://cdn.example.com/shirt.jpg",
      "url": "https://shop.example.com/shirt"
    }
    """#

    static func textPart(_ text: String) -> Part {
        .richText(RichText(partId: "p_\(text)", blocks: [.paragraph(.init(spans: [.text(text)]))]))
    }

    static func card() throws -> Products.Card {
        try LivechatFixtures.decoder.decode(Products.Card.self, from: Data(Self.cardJSON.utf8))
    }

    static func productsPart() throws -> Part {
        try LivechatFixtures.decoder.decode(Part.self, from: Data(#"""
        { "type": "products", "part_id": "pr_1", "products": [\#(Self.cardJSON)] }
        """#.utf8))
    }

    static func uploadMarkerPart() throws -> Part {
        try LivechatFixtures.decoder.decode(Part.self, from: Data(#"""
        {
          "type": "request_image_upload",
          "part_id": "upload_1",
          "accepted_types": ["image/png"],
          "max_size_bytes": 5242880
        }
        """#.utf8))
    }
}
