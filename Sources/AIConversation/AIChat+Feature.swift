//
//  AIChat+Feature.swift
//  AIConversation
//

import Foundation
import AIConversationEngine

public extension AIChat {

    /// A part of the chat the host switches on or off with ``Configuration``'s `features`. The
    /// chat requests the features it is configured with from the backend, which then offers the
    /// visitor only those the chatbot also has switched on in the Diverge dashboard.
    enum Feature: Sendable, Hashable, CaseIterable {
        /// Conversational search with product cards in the assistant's replies.
        case productRecommendations
        /// The assistant's contact, support-ticket and custom forms, and its requests for a photo.
        case contactForms
        /// The handover to a human agent and the livechat session that follows, with its
        /// waiting-room form and the header's livechat control.
        case livechat
    }
}

extension AIChat.Feature {

    /// The client profile this feature's responses belong to.
    var shownProfile: ClientProfile {
        switch self {
        case .productRecommendations: .productRecommendation
        case .contactForms: .contactForms
        case .livechat: .livechat
        }
    }
}
