//
//  ChatBannerDecodingTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversationEngine

/// Decodes `ChatBannerList` from the wire shapes in the Chatbot API spec.
@Suite("ChatBanner — decoding")
struct ChatBannerDecodingTests {

    @Test("a banner decodes with its colors and link, and a field this SDK does not know is ignored")
    func fullBanner() throws {
        let banners = try Self.decode("""
            {"id":"42","message":"Free shipping","background_color":"#1A1D56","text_color":"#FFFFFF",
             "cta_url":"https://shop.example.com/delivery","cta_label":" Read more ","cta_style":"button",
             "dismissible":true,"title":"Christmas"}
            """)

        #expect(banners == [ChatBanner(
            id: "42",
            message: "Free shipping",
            backgroundColor: "#1A1D56",
            textColor: "#FFFFFF",
            ctaUrl: "https://shop.example.com/delivery",
            ctaLabel: " Read more ",
            ctaStyle: .button,
            dismissible: true
        )])
        #expect(banners.first?.link?.label == "Read more")
        #expect(banners.first?.link?.url.absoluteString == "https://shop.example.com/delivery")
    }

    @Test("a banner without colors or a link decodes, and shows no link")
    func plainBanner() throws {
        let banners = try Self.decode("""
            {"id":"1","message":"Hi","background_color":null,"text_color":null,
             "cta_url":null,"cta_label":null,"cta_style":null,"dismissible":false}
            """)

        #expect(banners.count == 1)
        #expect(banners.first?.link == nil)
    }

    @Test("an unknown link style keeps the banner")
    func unknownStyle() throws {
        let banners = try Self.decode("""
            {"id":"1","message":"Hi","cta_url":"https://a.example","cta_label":"Go","cta_style":"chip","dismissible":false}
            """)

        #expect(banners.first?.ctaStyle == .unknown)
        #expect(banners.first?.link != nil)
    }

    @Test("a malformed banner and one with a blank text are left out")
    func skipsUnusableBanners() throws {
        let banners = try Self.decode("""
            {"id":7},{"id":"2","message":"  ","dismissible":false},{"id":"3","message":"Kept","dismissible":false}
            """)

        #expect(banners.map(\.id) == ["3"])
    }

    @Test("only an absolute http(s) address becomes a link", arguments: [
        "/sale", "javascript:alert(1)", "mailto:a@example.com", "shop.example.com", "https://", ""
    ])
    func refusesOtherAddresses(address: String) {
        let banner = ChatBanner(
            id: "1", message: "Hi", backgroundColor: nil, textColor: nil,
            ctaUrl: address, ctaLabel: "Go", ctaStyle: .link, dismissible: false
        )

        #expect(banner.link == nil)
    }

    private static func decode(_ banners: String) throws -> [ChatBanner] {
        let decoder = ChatService.decoder(baseURL: ChatServiceFixtures.baseURL)
        return try decoder.decode(ChatBannerList.self, from: Data(#"{"banners":[\#(banners)]}"#.utf8)).banners
    }
}
