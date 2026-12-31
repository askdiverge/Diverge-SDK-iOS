//
//  AIChat+Service.swift
//  AIConversation
//

import Foundation
import AIConversationEngine

extension AIChat {

    /// The client profiles a chat requests from the backend, sent on every authenticated call in
    /// `X-Diverge-Client-Profile`: one for each of the host's configured features, with contact
    /// forms and livechat together sent as customer service. The profiles follow `features` alone;
    /// with ``Attachments/disabled`` the chat drops photo requests itself.
    nonisolated static func clientProfiles(for features: Set<Feature>) -> [ClientProfile] {
        let customerService: [ClientProfile] =
            switch (features.contains(.contactForms), features.contains(.livechat)) {
            case (true, true): [.customerService]
            case (true, false): [.contactForms]
            case (false, true): [.livechat]
            case (false, false): []
            }
        return (features.contains(.productRecommendations) ? [.productRecommendation] : []) + customerService
    }

    /// The service a chat reaches the backend through: the host's hooks, the configured
    /// environment, this SDK's version and the client profiles of its configured features. The
    /// hooks act for the visitor `visitorSession` holds now, and stop once another replaces them.
    static func makeService(
        for configuration: Configuration,
        visitorSession: VisitorSession,
        session: URLSession = ChatService.makeSession()
    ) -> ChatService {
        ChatService(
            tokenProvider: visitorSession.whileCurrent(configuration.tokenProvider),
            onResetConversation: visitorSession.whileCurrent(configuration.resetConversation),
            onDeleteData: visitorSession.whileCurrent(configuration.deleteData),
            baseURL: configuration.environment.baseURL,
            session: session,
            sdkVersion: VersionInfo.current,
            clientProfiles: Self.clientProfiles(for: configuration.features)
        )
    }
}
