//
//  ChatService+Banners.swift
//  AIConversationEngine
//

import Foundation
import AIConversationCore

extension ChatService {

    /// Query item for the page the visitor is on, which the backend matches banners against.
    static let bannersPageQueryItem = "url"

    /// The banners to show on `page`, the host's page context. Only the address of a page goes out,
    /// because a URL ends up in server logs; for any other context, or `nil`, the backend picks the
    /// banners that show on every page.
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
        guard let page = Self.pageAddress(in: page) else { return base }
        var components = URLComponents()
        components.queryItems = [URLQueryItem(name: Self.bannersPageQueryItem, value: page)]
        // A server reads a bare "+" in a query as a space.
        components.percentEncodedQuery = components.percentEncodedQuery?.replacing("+", with: "%2B")
        return components.url(relativeTo: base)?.absoluteURL ?? base
    }

    /// The host's page context when it is a path from the root (`/sale/shoes`) or an absolute http(s) address; `nil`
    /// for any other text.
    package static func pageAddress(in context: String?) -> String? {
        guard
            let address = context?.trimmingCharacters(in: .whitespacesAndNewlines),
            !address.contains(where: \.isWhitespace)
        else {
            return nil
        }
        if address.hasPrefix("/") { return address }
        guard let url = URL(string: address), url.host() != nil else { return nil }
        return ["http", "https"].contains(url.scheme?.lowercased()) ? address : nil
    }
}
