//
//  AIChatInvalidateSessionTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversation
@testable import AIConversationEngine

@Suite("AIChat — invalidateSession")
@MainActor
struct AIChatInvalidateSessionTests {

    @Test("the next visitor gets a service with no token, and one is shared until then")
    func dropsToken() {
        let chat = Self.makeSUT()
        let before = chat.service
        #expect(chat.service === before)

        chat.invalidateSession()

        let after = chat.service
        #expect(after !== before)
        #expect(chat.service === after)
    }

    @Test("what the chat remembers about the visitor who left stays with them")
    func startsOver() {
        let chat = Self.makeSUT()
        let before = chat.ratingSession
        let cards = chat.liveCards
        before.markRated()

        chat.invalidateSession()

        #expect(!chat.ratingSession.hasRated)
        #expect(chat.liveCards !== cards)
    }

    @Test("metadata waiting for the visitor who left is dropped, and what is set after it is sent")
    func dropsWaitingMetadata() async throws {
        let chat = Self.makeSUT()
        let old = chat.sessionMetadata
        let oldPatcher = ScriptedPatcher(failures: [:], gate: nil)
        let newPatcher = ScriptedPatcher(failures: [:], gate: nil)
        chat.setMetadata(["customer": "first"])

        chat.invalidateSession()
        chat.setMetadata(["customer": "second"])
        let screen = NSObject()
        old.attach(oldPatcher.patch, for: screen)
        chat.sessionMetadata.attach(newPatcher.patch, for: screen)

        try await eventually { !newPatcher.sent.isEmpty }
        #expect(newPatcher.sent == [.init(metadata: ["customer": .string("second")], signedMetadata: nil)])
        #expect(oldPatcher.sent.isEmpty)
    }

    @Test("a call on one shared instance reaches the others, and leaves a direct one alone")
    func reachesSharedInstances() {
        AIChat.configure(Self.configuration)
        let shown = AIChat()
        let direct = AIChat(Self.configuration)
        let shownService = shown.service
        let directService = direct.service

        AIChat().invalidateSession()

        #expect(shown.service !== shownService)
        #expect(direct.service === directService)
    }

    @Test("work left running for the visitor who left no longer reaches the host's hooks")
    func stopsHooks() async throws {
        let calls = Recorder<String>()
        let session = VisitorSession()
        let hook = session.whileCurrent { calls.record("called") }
        try await hook()

        session.invalidate()

        await #expect(throws: CancellationError.self) { try await hook() }
        try await session.whileCurrent { calls.record("called for the next visitor") }()
        #expect(calls.values == ["called", "called for the next visitor"])
    }

    @Test("a reset the visitor who left had started does not reset the next one")
    func stopsReset() async {
        let resets = Recorder<Int>()
        let chat = AIChat(.init(
            tokenProvider: { "token" },
            resetConversation: { resets.record(1); return "token" },
            deleteData: {}
        ))
        let service = chat.service

        chat.invalidateSession()

        await #expect(throws: (any Error).self) { try await service.resetConversation() }
        #expect(resets.count == 0)
    }

    private static let configuration = AIChat.Configuration(
        tokenProvider: { "token" },
        resetConversation: { "token" },
        deleteData: {}
    )

    private static func makeSUT() -> AIChat {
        AIChat(Self.configuration)
    }
}
