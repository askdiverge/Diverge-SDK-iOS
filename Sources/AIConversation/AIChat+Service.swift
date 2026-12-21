//
//  AIChat+Service.swift
//  AIConversation
//

import Foundation
import AIConversationEngine

extension AIChat {

    /// The client profiles a chat requests from the backend, sent on every authenticated call in
    /// `X-Diverge-Client-Profile`: one for each of the host's configured features. ``Attachments``
    /// leaves the profiles as they are; with ``Attachments/disabled`` the chat drops photo requests
    /// itself.
    nonisolated static func clientProfiles(for features: Set<Feature>) -> [ClientProfile] {
        features.map(\.clientProfile)
    }

    /// The service a chat reaches the backend through: the host's hooks, the configured
    /// environment, this SDK's version and the client profiles of its configured features.
    nonisolated static func makeService(
        for configuration: Configuration,
        session: URLSession = ChatService.makeSession()
    ) -> ChatService {
        ChatService(
            tokenProvider: configuration.tokenProvider,
            onResetConversation: configuration.resetConversation,
            onDeleteData: configuration.deleteData,
            baseURL: configuration.environment.baseURL,
            session: session,
            sdkVersion: VersionInfo.current,
            clientProfiles: Self.clientProfiles(for: configuration.features)
        )
    }
}
