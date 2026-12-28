//
//  SuggestionGridAccessibilityTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversation
@testable import AIConversationEngine

/// Pins the VoiceOver contract of a suggestion card: what is spoken as its label and hint. The
/// `.isButton` trait comes from wrapping the card in `Button`, which is structural.
@Suite("SuggestionGridView — accessibility contract")
struct SuggestionGridAccessibilityTests {

    @Test("the label is the title, then the description when there is one", arguments: [
        ("See all products from this look.", "Outfit 2. See all products from this look."),
        ("", "Outfit 2"),
        (nil, "Outfit 2")
    ] as [(String?, String)])
    func label(description: String?, expected: String) {
        let card = Suggestions.Card(
            id: "outfit_2",
            title: "Outfit 2",
            description: description,
            imageUrl: URL(string: "https://cdn.example.com/outfits/outfit-2.jpg")!,
            promptText: "Show me outfit 2"
        )

        #expect(SuggestionGridView.accessibilityLabel(for: card) == expected)
    }

    /// Under `swift test` String Catalogs are not compiled and the key echoes itself, so assert
    /// only that the hint is wired, and read its translations from the catalog.
    @Test("the hint is wired to a string translated in every locale")
    func hintIsTranslated() throws {
        #expect(!SuggestionGridView.accessibilityHint.isEmpty)
        try StringCatalog.expectKeysInEveryLocale(["suggestion.sendHint"])
    }
}
