//
//  AIChat+Service.swift
//  AIConversation
//

import Foundation
import AIConversationEngine

extension AIChat {

    /// Every feature this build requests from the backend, sent on every authenticated call in
    /// `X-Diverge-Client-Profile`. With ``Attachments/disabled`` the build still requests customer
    /// service and drops photo requests itself.
    nonisolated static let requestedClientProfiles: [ClientProfile] = [
        .productRecommendation,
        .customerService
    ]

    /// The service a chat reaches the backend through: the host's hooks, the configured
    /// environment, this SDK's version and ``requestedClientProfiles``.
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
            clientProfiles: Self.requestedClientProfiles
        )
    }
}
