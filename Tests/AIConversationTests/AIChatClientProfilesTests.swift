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
struct AIChatClientProfilesTests {

    @Test("a chat's requests declare product recommendation and customer service")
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

    // MARK: - SUT

    private func makeSUT(
        attachments: AIChat.Attachments
    ) -> (ChatService, RecordingURLProtocol.Recorder) {
        let (session, recorder) = RecordingURLProtocol.makeSession(
            stub: .init(body: Data(#"{"messages":[],"next_cursor":null}"#.utf8))
        )
        let configuration = AIChat.Configuration(
            tokenProvider: { "token-1" },
            resetConversation: { "token-2" },
            deleteData: {},
            attachments: attachments
        )

        return (AIChat.makeService(for: configuration, session: session), recorder)
    }
}
