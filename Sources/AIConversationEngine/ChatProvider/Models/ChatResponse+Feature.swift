//
//  ChatResponse+Feature.swift
//  AIConversationEngine
//

import Foundation

extension ChatResponse {

    /// The feature a response belongs to, as the client profile that requests it: product cards
    /// to product recommendation; forms, the handover card and photo requests to customer service.
    /// `nil` for a response every chat shows.
    var feature: ClientProfile? {
        switch self {
        case .products:
            .productRecommendation
        case .form, .requestImageUpload, .requestHumanAgent:
            .customerService
        case .text, .table, .agentText, .image, .file, .livechatNote, .systemNote, .placeholder:
            nil
        }
    }

    /// Whether a chat showing `features` shows this response.
    func isShown(in features: Set<ClientProfile>) -> Bool {
        self.feature.map(features.contains) ?? true
    }
}
