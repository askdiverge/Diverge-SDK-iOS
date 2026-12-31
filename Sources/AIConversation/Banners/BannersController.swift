//
//  BannersController.swift
//  AIConversation
//

import Foundation
import AIConversationEngine

/// Loads the shop's banners for the page the visitor opened the chat from (`GET /banners`), and
/// hides the ones they dismiss.
@MainActor
@Observable
final class BannersController {

    /// Fetches the banners for a page.
    typealias Fetcher = @Sendable (String?) async throws -> [ChatBanner]

    private var loaded: [ChatBanner] = []
    private let dismissed: DismissedBanners
    /// The page `loaded` belongs to.
    @ObservationIgnored private var page: String?
    @ObservationIgnored private var loading: Task<Void, Never>?
    @ObservationIgnored private let fetchBanners: Fetcher
    @ObservationIgnored private let pageContext: @Sendable () async -> String?

    /// The banners on screen, in the backend's order.
    var visible: [ChatBanner] {
        self.loaded.filter { !self.dismissed.contains($0) }
    }

    init(
        dismissed: DismissedBanners,
        pageContext: @escaping @Sendable () async -> String?,
        fetchBanners: @escaping Fetcher
    ) {
        self.dismissed = dismissed
        self.pageContext = pageContext
        self.fetchBanners = fetchBanners
    }

    /// Loads the banners for the visitor's current page, in place of a load still under way. Those
    /// of another page go at once.
    func load() {
        self.loading?.cancel()
        self.loading = Task { [weak self, pageContext = self.pageContext, fetchBanners = self.fetchBanners] in
            // Two pages the host describes in words get the same banners, so they count as one.
            let page = ChatService.pageAddress(in: await pageContext())
            guard !Task.isCancelled else { return }
            self?.move(to: page)
            // Banners are decoration: a failed load, a 401 included, leaves them as they are.
            guard let banners = try? await fetchBanners(page), !Task.isCancelled else { return }
            self?.loaded = banners
        }
    }

    func dismiss(_ banner: ChatBanner) {
        self.dismissed.insert(banner)
    }

    private func move(to page: String?) {
        guard page != self.page else { return }
        self.page = page
        self.loaded = []
    }
}
