//
//  DismissedBanners.swift
//  AIConversation
//

import Foundation
import AIConversationEngine

/// Remembers the banners the visitor hid, so opening the chat again doesn't bring them back.
///
/// A banner counts as the same one while its content is unchanged, as on the web: the shop editing
/// it shows it again. ``VisitorSession`` holds it, because each presentation builds a new view model.
@MainActor
@Observable
final class DismissedBanners {

    private var banners: Set<ChatBanner> = []

    func insert(_ banner: ChatBanner) {
        self.banners.insert(banner)
    }

    func contains(_ banner: ChatBanner) -> Bool {
        self.banners.contains(banner)
    }
}
