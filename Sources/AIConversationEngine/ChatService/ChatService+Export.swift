//
//  ChatService+Export.swift
//  AIConversationEngine
//

import Foundation
import AIConversationCore

extension ChatService {

    /// Everything stored about the visitor, as the JSON document the backend wrote: conversations,
    /// livechat sessions, attachments and support tickets. Session-bound — a 401 surfaces as
    /// ``ChatServiceError/sessionExpired``.
    ///
    /// [API ref](https://docs.askdiverge.ai/api#chatbot-api/tag/visitor-privacy/GET/api/v1/chat/export)
    package func exportData() async throws(ChatServiceError) -> Data {
        try await self.mappingErrors {
            try await self.tokenStore.retrieve(onAuthFailure: .surfaceExpiry) { token in
                try await self.network.data(from: self.url(for: .export), headers: self.headers(token: token))
            }
        }
    }
}
