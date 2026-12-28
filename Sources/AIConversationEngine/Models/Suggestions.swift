//
//  Suggestions.swift
//  AIConversationEngine
//

import Foundation

/// A set of follow-up prompts the assistant offers as cards. Tapping one sends its `promptText` as
/// the visitor's next message.
/// [API ref](https://docs.askdiverge.ai/api#model/suggestionscontent)
package struct Suggestions: Decodable, Sendable, Equatable {

    package let partId: String
    package let suggestions: [Card]
}

extension Suggestions {

    /// [API ref](https://docs.askdiverge.ai/api#model/suggestioncard)
    package struct Card: Decodable, Sendable, Equatable {

        package let id: String
        package let title: String
        package let description: String?
        package let imageUrl: URL
        /// Sent as the visitor's next message when the card is tapped.
        package let promptText: String
    }
}
