//
//  SuggestionCardView.swift
//  AIConversation
//

import SwiftUI
import AIConversationEngine

/// A single follow-up prompt the assistant offers: its image, title and optional description,
/// laid out like a product card.
struct SuggestionCardView: View {

    @Environment(\.appearance) private var appearance

    let card: Suggestions.Card

    var body: some View {
        VStack(alignment: .leading, spacing: self.appearance.spacing.units(2)) {
            ClippedRemoteImage(url: self.card.imageUrl) {
                ImageFailureView()
            }
            .aspectRatio(0.7, contentMode: .fit)
            .accessibilityHidden(true)

            Text(self.card.title)
                .font(self.appearance.font(size: 13, weight: .bold))
                .foregroundStyle(self.appearance.theme.primaryText)

            if let description = self.card.description {
                Text(description)
                    .font(self.appearance.font(size: 12))
                    .foregroundStyle(self.appearance.theme.secondaryText)
            }

            Spacer(minLength: 0)
        }
    }
}
