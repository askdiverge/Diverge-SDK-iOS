//
//  ChatServiceExportTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversationEngine

/// `GET /export` as `URLSession` sends it. `ScriptedURLProtocol` answers in process; no server is
/// involved.
@Suite("ChatService — visitor data export on the wire")
struct ChatServiceExportTests {

    @Test("the export comes back byte for byte from GET /export with the bearer and SDK headers")
    func exportsVerbatim() async throws {
        let body = Data(#"{"visitor_id":"v_1",  "conversations":[], "price":1.10}"#.utf8)
        let (sut, script) = ChatServiceFixtures.makeSUT(responses: [.init(status: 200, body: body)])

        let data = try await sut.exportData()

        #expect(data == body)
        let request = try #require(script.requests.first)
        #expect(request.url?.path() == "/api/v1/chat/export")
        #expect(request.request.httpMethod == "GET")
        #expect(request.header("Authorization") == "Bearer host-token")
        #expect(request.header(ChatService.sdkPlatformHeader) == "ios")
        #expect(request.header(ChatService.sdkVersionHeader) == "9.8.7")
        #expect(request.header(ChatService.clientProfileHeader) == "product-recommendation")
    }

    @Test("a 401 on /export surfaces as sessionExpired")
    func unauthorizedSurfacesExpiry() async {
        let (sut, _) = ChatServiceFixtures.makeSUT(responses: [.init(status: 401, body: Data())])

        await #expect {
            _ = try await sut.exportData()
        } throws: { error in
            if case ChatServiceError.sessionExpired = error { true } else { false }
        }
    }

    @Test("an error answer is thrown, so its body is never saved as the visitor's data")
    func serverErrorThrows() async {
        let (sut, _) = ChatServiceFixtures.makeSUT(responses: [
            .init(status: 500, body: Data(#"{"error":{"code":"internal","message":"x"}}"#.utf8))
        ])

        await #expect(throws: ChatServiceError.self) { _ = try await sut.exportData() }
    }
}
