//
//  IconButtonAccessibilityTests.swift
//  AIConversationTests
//

import Testing
@testable import AIConversation

@Suite("Icon buttons — accessibility labels")
struct IconButtonAccessibilityTests {

    @Test("the send, reset, privacy and scroll-to-bottom labels exist in every locale")
    func labelsAreLocalised() throws {
        try StringCatalog.expectKeysInEveryLocale([
            "input.send", "chat.reset", "privacy.title", "chat.scrollToBottom"
        ])
    }
}
