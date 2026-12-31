//
//  BannerColorsTests.swift
//  AIConversationTests
//

import SwiftUI
import Testing
@testable import AIConversation
@testable import AIConversationEngine

@Suite("BannerCard.Colors — fallbacks")
struct BannerColorsTests {

    private let theme = ChatAppearance.Theme.default

    @Test("the banner's own colors are used, and a missing one falls back alone")
    func ownColors() throws {
        let both = self.makeSUT(background: "#112233", text: "#AABBCC")
        #expect(both.fill == Color(hex: "#112233"))
        #expect(both.foreground == Color(hex: "#AABBCC"))

        let fillOnly = self.makeSUT(background: "#112233", text: nil)
        #expect(fillOnly.fill == Color(hex: "#112233"))
        #expect(fillOnly.foreground == self.theme.accentForeground)
    }

    @Test("when either color doesn't parse, both fall back", arguments: [
        ("tomato!", "#AABBCC"), ("#112233", "rgb(1, 2)"), (nil, nil)
    ] as [(String?, String?)])
    func fallsBackTogether(background: String?, text: String?) {
        let sut = self.makeSUT(background: background, text: text)

        #expect(sut.fill == self.theme.accent)
        #expect(sut.foreground == self.theme.accentForeground)
    }

    private func makeSUT(background: String?, text: String?) -> BannerCard.Colors {
        BannerCard.Colors(
            banner: ChatBanner(
                id: "1", message: "Hi", backgroundColor: background, textColor: text,
                ctaUrl: nil, ctaLabel: nil, ctaStyle: nil, dismissible: false
            ),
            theme: self.theme
        )
    }
}
