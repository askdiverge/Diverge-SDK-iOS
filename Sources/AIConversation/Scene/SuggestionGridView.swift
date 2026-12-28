//
//  SuggestionGridView.swift
//  AIConversation
//

import SwiftUI
import AIConversationEngine

/// Lays out a bot response's suggestions as a two-column grid. Tapping a card hands its
/// `promptText` to `onSelect`; the grid dims while the environment disables it.
struct SuggestionGridView: View {

    @Environment(\.appearance) private var appearance
    @Environment(\.isEnabled) private var isEnabled

    let cards: [Suggestions.Card]
    let onSelect: (String) -> Void

    var body: some View {
        LazyVGrid(
            columns: [GridItem(.flexible(), spacing: self.appearance.spacing.units(2)), GridItem(.flexible())],
            alignment: .leading,
            spacing: self.appearance.spacing.units(3)
        ) {
            ForEach(self.cards, id: \.id) { card in
                Button {
                    self.onSelect(card.promptText)
                } label: {
                    SuggestionCardView(card: card)
                }
                .buttonStyle(.plain)
                .contentShape(.rect)
                .accessibilityLabel(Self.accessibilityLabel(for: card))
                .accessibilityHint(Self.accessibilityHint)
            }
        }
        .opacity(self.isEnabled ? 1 : 0.5)
    }
}

// MARK: - Accessibility contract

extension SuggestionGridView {

    /// VoiceOver label: the title, then the description when there is one. The image is
    /// decorative.
    static func accessibilityLabel(for card: Suggestions.Card) -> String {
        guard let description = card.description, !description.isEmpty else { return card.title }
        return "\(card.title). \(description)"
    }

    /// VoiceOver hint: what activating a card does.
    static var accessibilityHint: String {
        L10n.suggestionSendHint.string
    }
}
