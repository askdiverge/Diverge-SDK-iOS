//
//  AIChat+Feature.swift
//  AIConversation
//

import Foundation
import AIConversationEngine

public extension AIChat {

    /// A part of the chat the host switches on or off with ``Configuration``'s `features`.
    ///
    /// The chat requests product recommendations, contact forms and livechat from the backend,
    /// which then offers the visitor only those the chatbot also has switched on in the Diverge
    /// dashboard. The others are the SDK's own: without one, the chat doesn't offer it and makes none of
    /// its calls.
    enum Feature: Sendable, Hashable, CaseIterable {
        /// Conversational search with product cards in the assistant's replies.
        case productRecommendations
        /// The assistant's contact, support-ticket and custom forms, and its requests for a photo.
        case contactForms
        /// The handover to a human agent and the livechat session that follows, with its
        /// waiting-room form and the header's livechat control.
        case livechat
        /// Adding photos: the composer's attach control and, with ``contactForms``, the photo fields
        /// in forms and the assistant's requests for a photo. Without it a photo field says photos
        /// are unavailable, and a form that requires one can't be submitted.
        case photos
        /// The question on close how the conversation went. It also needs the host's `onClose`. The
        /// rating of a livechat session belongs to ``livechat``.
        case conversationRating
        /// The shop's banners above the conversation.
        case banners
        /// The privacy sheet's row that downloads the data stored about the visitor.
        case dataDownload
    }
}

extension AIChat.Feature {

    /// The client profile this feature's responses belong to; `nil` for a feature the assistant's
    /// replies carry nothing of.
    var shownProfile: ClientProfile? {
        switch self {
        case .productRecommendations: .productRecommendation
        case .contactForms: .contactForms
        case .livechat: .livechat
        case .photos, .conversationRating, .banners, .dataDownload: nil
        }
    }
}
