//
//  ChatServiceBannersTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversationEngine

/// `GET /banners` as `URLSession` sends it. `ScriptedURLProtocol` answers in process; no server is
/// involved.
@Suite("ChatService — banners on the wire")
struct ChatServiceBannersTests {

    @Test("the page goes in the url query item, encoded, with the bearer and SDK headers")
    func sendsPage() async throws {
        let (sut, script) = ChatServiceFixtures.makeSUT(responses: [.init(body: Data(#"{"banners":[]}"#.utf8))])

        let banners = try await sut.fetchBanners(page: " https://shop.example.com/sale?size=36+&sort=new ")

        #expect(banners.isEmpty)
        let request = try #require(script.requests.first)
        #expect(request.url?.absoluteString == ChatServiceFixtures.baseURL.absoluteString
            + "/api/v1/chat/banners?url=https://shop.example.com/sale?size%3D36%2B%26sort%3Dnew")
        #expect(request.request.httpMethod == "GET")
        #expect(request.header("Authorization") == "Bearer host-token")
        #expect(request.header(ChatService.sdkPlatformHeader) == "ios")
    }

    @Test("a path from the root goes out as it is")
    func sendsPath() async throws {
        let (sut, script) = ChatServiceFixtures.makeSUT(responses: [.init(body: Data(#"{"banners":[]}"#.utf8))])

        _ = try await sut.fetchBanners(page: "/sale/shoes")

        #expect(script.requests.first?.url?.query() == "url=/sale/shoes")
    }

    @Test("context that is not a page's address stays out of the URL",
          arguments: [nil, "  ", "Order 1042, Jane Doe", "/sale for Jane", "order-1042", "app://sale"])
    func omitsOtherContext(page: String?) async throws {
        let (sut, script) = ChatServiceFixtures.makeSUT(responses: [.init(body: Data(#"{"banners":[]}"#.utf8))])

        _ = try await sut.fetchBanners(page: page)

        #expect(script.requests.first?.url?.query() == nil)
        #expect(script.requests.first?.url?.path() == "/api/v1/chat/banners")
    }

    @Test("a 401 keeps the token, so the next call goes out with it at once")
    func unauthorizedKeepsToken() async throws {
        let fetches = Recorder<Bool>()
        let (script, session) = ScriptedURLProtocol.make(responses: [
            .init(status: 401), .init(body: Data(#"{"banners":[]}"#.utf8))
        ])
        let sut = ChatService(
            tokenProvider: {
                fetches.record(true)
                return "host-token"
            },
            onResetConversation: { "host-token" },
            onDeleteData: {},
            baseURL: ChatServiceFixtures.baseURL,
            session: session,
            sdkVersion: "9.8.7",
            clientProfiles: [.productRecommendation]
        )

        await #expect(throws: ChatServiceError.self) { _ = try await sut.fetchBanners(page: nil) }
        _ = try await sut.fetchBanners(page: nil)

        #expect(fetches.count == 1)
        #expect(script.requests.count == 2)
    }
}
