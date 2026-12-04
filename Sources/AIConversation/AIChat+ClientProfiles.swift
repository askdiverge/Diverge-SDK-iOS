//
//  AIChat+ClientProfiles.swift
//  AIConversation
//

import Foundation
import AIConversationEngine

extension AIChat {

    /// Every feature this build requests from the backend, sent on every authenticated call in
    /// `X-Diverge-Client-Profile`. The build has UI for each of them.
    nonisolated static let requestedClientProfiles: [ClientProfile] = [
        .productRecommendation,
        .customerService
    ]
}
