//
//  ChatViewModelFeatureTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversation
@testable import AIConversationEngine

/// The features the SDK switches in the chat itself. Banners, which load as the chat opens, are in
/// ``ChatViewModelOpeningTests``.
@Suite("ChatView.ViewModel — features")
@MainActor
struct ChatViewModelFeatureTests {

    @Test("photos need the feature and an attachment source", arguments: [
        (true, AIChat.Attachments.photoLibrary, true),
        (true, .disabled, false),
        (false, .photoLibrary, false)
    ])
    func photos(isOn: Bool, attachments: AIChat.Attachments, isOffered: Bool) {
        let sut = Self.makeSUT(.photos, isOn: isOn, attachments: attachments)

        #expect(sut.offersAttachments == isOffered)
        #expect(sut.canAttach == isOffered)
    }

    @Test("the rating on close needs the feature and the host's rating", arguments: [
        (true, AIChat.Rating.enabled, true),
        (true, .disabled, false),
        (false, .enabled, false)
    ])
    func conversationRating(isOn: Bool, rating: AIChat.Rating, isOffered: Bool) async throws {
        let provider = StubChatProviding()
        let sut = Self.makeSUT(.conversationRating, isOn: isOn, rating: rating, provider: provider)
        provider.publish(ConversationSnapshot(
            user: [Identified(model: [.text(AttributedString("Hi"))])],
            incoming: [],
            isUserInitiatedConversation: true,
            streamingTurnID: nil,
            liveTurnIDs: [],
            canLoadOlder: false
        ))
        try await eventually { sut.snapshot?.user.isEmpty == false }

        #expect(sut.shouldOfferRating == isOffered)
    }

    @Test("the data download follows its feature", arguments: [true, false])
    func dataDownload(isOn: Bool) {
        #expect(Self.makeSUT(.dataDownload, isOn: isOn).offersDataDownload == isOn)
    }

    /// A chat with every feature, or every one but `feature`.
    private static func makeSUT(
        _ feature: AIChat.Feature,
        isOn: Bool,
        attachments: AIChat.Attachments = .photoLibrary,
        rating: AIChat.Rating = .enabled,
        provider: StubChatProviding = StubChatProviding()
    ) -> ChatView.ViewModel {
        let all = Set(AIChat.Feature.allCases)
        return .forTesting(
            provider: provider,
            attachments: attachments,
            features: isOn ? all : all.subtracting([feature]),
            onClose: {},
            conversationRatingMode: rating
        )
    }
}
