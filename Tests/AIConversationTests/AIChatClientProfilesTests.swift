//
//  AIChatClientProfilesTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversation
import AIConversationEngine

/// No server is involved: `RecordingURLProtocol` intercepts at the `URLProtocol` layer and
/// replays a scripted response, so these tests read the headers the chat's service sends.
@Suite("AIChat — client profiles")
@MainActor
struct AIChatClientProfilesTests {

    @Test("by default a chat requests product recommendation and customer service")
    func chatRequestsDeclareCustomerService() async throws {
        let (sut, recorder) = self.makeSUT(attachments: .photoLibrary)

        _ = try await sut.fetchHistory(cursor: nil)

        let request = try #require(recorder.requests.first)
        #expect(
            request.header(ChatService.clientProfileHeader)
                == "product-recommendation, customer-service"
        )
    }

    @Test("a chat without attachments still declares customer service")
    func chatWithoutAttachmentsDeclaresCustomerService() async throws {
        let (sut, recorder) = self.makeSUT(attachments: .disabled)

        _ = try await sut.fetchHistory(cursor: nil)

        let request = try #require(recorder.requests.first)
        #expect(
            request.header(ChatService.clientProfileHeader)
                == "product-recommendation, customer-service"
        )
    }

    @Test("a chat with only product recommendations requests only product recommendation")
    func chatWithProductRecommendationsOnly() async throws {
        let (sut, recorder) = self.makeSUT(features: [.productRecommendations])

        _ = try await sut.fetchHistory(cursor: nil)

        let request = try #require(recorder.requests.first)
        #expect(request.header(ChatService.clientProfileHeader) == "product-recommendation")
    }

    @Test(
        "contact forms and livechat go as customer service together, and alone as their own value",
        arguments: [
            ([AIChat.Feature.contactForms, .livechat], "customer-service"),
            ([.contactForms], "contact-forms"),
            ([.livechat], "livechat"),
            ([.productRecommendations, .contactForms], "product-recommendation, contact-forms")
        ]
    )
    func customerServiceProfiles(features: [AIChat.Feature], header: String) async throws {
        let (sut, recorder) = self.makeSUT(features: Set(features))

        _ = try await sut.fetchHistory(cursor: nil)

        let request = try #require(recorder.requests.first)
        #expect(request.header(ChatService.clientProfileHeader) == header)
    }

    @Test("a feature the backend has no profile for leaves the header as it is",
          arguments: [AIChat.Feature.photos, .conversationRating, .banners, .dataDownload])
    func ownFeaturesStayOutOfHeader(feature: AIChat.Feature) {
        #expect(feature.shownProfile == nil)
        #expect(AIChat.clientProfiles(for: [feature]).isEmpty)
        #expect(AIChat.clientProfiles(for: [.livechat, feature]) == [.livechat])
    }

    @Test("a chat with no features still sends the header, empty")
    func chatWithNoFeaturesSendsAnEmptyHeader() async throws {
        let (sut, recorder) = self.makeSUT(features: [])

        _ = try await sut.fetchHistory(cursor: nil)

        let request = try #require(recorder.requests.first)
        #expect(request.header(ChatService.clientProfileHeader) == "")
    }

    @Test("each feature shows the responses of its own client profile")
    func featuresShowTheirOwnProfile() {
        #expect(AIChat.Feature.productRecommendations.shownProfile == .productRecommendation)
        #expect(AIChat.Feature.contactForms.shownProfile == .contactForms)
        #expect(AIChat.Feature.livechat.shownProfile == .livechat)
    }

    // MARK: - SUT

    private func makeSUT(
        attachments: AIChat.Attachments = .photoLibrary,
        features: Set<AIChat.Feature>? = nil
    ) -> (ChatService, RecordingURLProtocol.Recorder) {
        let (session, recorder) = RecordingURLProtocol.makeSession(
            stub: .init(body: Data(#"{"messages":[],"next_cursor":null}"#.utf8))
        )
        let configuration = if let features {
            AIChat.Configuration(
                tokenProvider: { "token-1" },
                resetConversation: { "token-2" },
                deleteData: {},
                attachments: attachments,
                features: features
            )
        } else {
            AIChat.Configuration(
                tokenProvider: { "token-1" },
                resetConversation: { "token-2" },
                deleteData: {},
                attachments: attachments
            )
        }

        return (AIChat.makeService(for: configuration, visitorSession: VisitorSession(), session: session), recorder)
    }
}
