//
//  ChatViewModelPromptTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversation
@testable import AIConversationEngine

/// A suggestion card's prompt as the view model sends it, over ``StubChatProviding``.
@Suite("ChatView.ViewModel — suggestion prompts")
@MainActor
struct ChatViewModelPromptTests {

    @Test("a tapped prompt is sent trimmed and leaves the composer's draft alone")
    func sendsPromptKeepingDraft() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(provider: provider)
        viewModel.currentMessage = "half-written question"

        try await viewModel.send(prompt: "  Show me outfit 2\n")

        #expect(provider.lastSent == "Show me outfit 2")
        #expect(provider.lastAttachments.isEmpty)
        #expect(viewModel.currentMessage == "half-written question")
    }

    @Test("a blank prompt sends nothing")
    func blankPromptSendsNothing() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(provider: provider)

        try await viewModel.send(prompt: " \n")

        #expect(provider.lastSent == nil)
    }

    @Test("cards can't send while a prompt is still sending")
    func cardsWaitForSend() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(provider: provider)
        var canSendWhileSending: Bool?
        provider.onSend = { canSendWhileSending = viewModel.canSendPrompt }

        #expect(viewModel.canSendPrompt)
        try await viewModel.send(prompt: "Show me outfit 2")

        #expect(canSendWhileSending == false)
        #expect(viewModel.canSendPrompt)
    }

    @Test("a prompt that fails to send shows a notice and gives nothing to the composer")
    func failedPromptShowsNotice() async throws {
        let draft = ChatProvider.SendFailure.Draft(text: "Show me outfit 2", attachments: [])
        let viewModel = ChatView.ViewModel.forTesting(
            provider: StubChatProviding(sendFailure: .retry(popped: draft, body: nil))
        )

        try await viewModel.send(prompt: "Show me outfit 2")

        #expect(viewModel.notice?.message == L10n.noticeSendFailed.string)
        #expect(viewModel.currentMessage.isEmpty)
    }

    @Test("a prompt the session expired under ends the session and keeps the composer's draft")
    func expiredPromptEndsSession() async {
        let viewModel = ChatView.ViewModel.forTesting(provider: StubChatProviding(sendFailure: .sessionExpired))
        viewModel.currentMessage = "half-written question"

        await #expect(throws: ChatView.SessionEnded.self) {
            try await viewModel.send(prompt: "Show me outfit 2")
        }

        #expect(viewModel.currentMessage == "half-written question")
    }
}
