//
//  SuggestionsDecodingTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversationEngine

/// Decodes the `suggestions` part and its stream deltas from the wire shapes in the Chatbot API
/// spec (`SuggestionsContent`, `SuggestionCard`, `start_part` + `part_type=suggestions`,
/// `append_suggestion`).
@Suite("Suggestions — decoding")
struct SuggestionsDecodingTests {

    private let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return decoder
    }()

    @Test("a suggestions part decodes its cards, with and without a description")
    func suggestionsPart() throws {
        let part = try self.decoder.decode(
            Part.self,
            from: Data("""
                {"type":"suggestions","part_id":"part_suggestions_1","suggestions":[
                    {"id":"outfit_1","title":"Outfit 1","description":"See all products from this look.",
                     "image_url":"https://cdn.example.com/outfits/outfit-1.jpg","prompt_text":"Show me outfit 1"},
                    {"id":"outfit_2","title":"Outfit 2",
                     "image_url":"https://cdn.example.com/outfits/outfit-2.jpg","prompt_text":"Show me outfit 2"}
                ]}
                """.utf8)
        )

        #expect(part == .suggestions(Suggestions(
            partId: "part_suggestions_1",
            suggestions: [
                Self.card(id: "outfit_1", description: "See all products from this look."),
                Self.card(id: "outfit_2", description: nil)
            ]
        )))
    }

    @Test("start_part with part_type suggestions opens a suggestions part")
    func startSuggestions() throws {
        let delta = try self.decoder.decode(
            PartDelta.self,
            from: Data(#"{"action":"start_part","part_type":"suggestions"}"#.utf8)
        )

        #expect(delta == .suggestions(.start))
    }

    @Test("append_suggestion carries one finished card")
    func appendSuggestion() throws {
        let delta = try self.decoder.decode(
            PartDelta.self,
            from: Data("""
                {"action":"append_suggestion","suggestion":{"id":"outfit_2","title":"Outfit 2",
                 "image_url":"https://cdn.example.com/outfits/outfit-2.jpg","prompt_text":"Show me outfit 2"}}
                """.utf8)
        )

        #expect(delta == .suggestions(.appendSuggestion(Self.card(id: "outfit_2", description: nil))))
    }
}

// MARK: - Fixtures

private extension SuggestionsDecodingTests {

    /// The card the spec's examples describe for `id`, numbered by its last character.
    static func card(id: String, description: String?) -> Suggestions.Card {
        let number = id.suffix(1)
        return Suggestions.Card(
            id: id,
            title: "Outfit \(number)",
            description: description,
            imageUrl: URL(string: "https://cdn.example.com/outfits/outfit-\(number).jpg")!,
            promptText: "Show me outfit \(number)"
        )
    }
}
