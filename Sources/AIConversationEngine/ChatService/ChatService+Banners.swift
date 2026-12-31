//
//  ChatService+Banners.swift
//  AIConversationEngine
//

import Foundation
import AIConversationCore

extension ChatService {

    /// Query item for the page the visitor is on, which the backend matches banners against.
    static let bannersPageQueryItem = "url"

    /// The banners to show on `page`, the host's page context; `nil` asks for those of every page.
    /// A 401 keeps the cached token: a backend without this route also answers 401, so the
    /// session's own calls decide whether it ended.
    ///
    /// [API ref](https://docs.askdiverge.ai/api#chatbot-api/tag/visitor-config/GET/api/v1/chat/banners)
    package func fetchBanners(page: String?) async throws(ChatServiceError) -> [ChatBanner] {
        let url = self.bannersURL(page: page)
        return try await self.mappingErrors {
            let list: ChatBannerList = try await self.tokenStore.retrieve(onAuthFailure: .keepToken) { token in
                try await self.network.get(url: url, headers: self.headers(token: token))
            }
            return list.banners
        }
    }

    private func bannersURL(page: String?) -> URL {
        let base = self.url(for: .banners)
        guard let page = page?.trimmingCharacters(in: .whitespacesAndNewlines), !page.isEmpty else { return base }
        var components = URLComponents()
        components.queryItems = [URLQueryItem(name: Self.bannersPageQueryItem, value: page)]
        // A server reads a bare "+" in a query as a space.
        components.percentEncodedQuery = components.percentEncodedQuery?.replacing("+", with: "%2B")
        return components.url(relativeTo: base)?.absoluteURL ?? base
    }
}
