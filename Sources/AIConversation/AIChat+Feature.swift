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
        /// Contact, support-ticket and custom forms, the handover to a human agent with the
        /// livechat session that follows, and the assistant's requests for a photo.
        case customerService
    }
}

extension AIChat.Feature {

    /// The client profile that requests this feature on the wire.
    var clientProfile: ClientProfile {
        switch self {
        case .productRecommendations: .productRecommendation
        case .customerService: .customerService
        }
    }
}
