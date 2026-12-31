//
//  ChatViewModelSendTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversation
@testable import AIConversationEngine

/// The composer's send as the view model drives it, over ``StubChatProviding``.
@Suite("ChatView.ViewModel — sending")
@MainActor
struct ChatViewModelSendTests {

    @Test(
        "a send refused while a reply or another operation is in flight keeps its text; a reply says to wait",
        arguments: [ChatProvider.SendFailure.Reason.streaming, .operation]
    )
    func busySendKeepsText(reason: ChatProvider.SendFailure.Reason) async throws {
        let viewModel = ChatView.ViewModel.forTesting(provider: StubChatProviding(sendFailure: .busy(reason)))
        viewModel.currentMessage = "hi"

        try await viewModel.send()

        #expect(viewModel.currentMessage == "hi")
        #expect(viewModel.notice?.message == (reason == .streaming ? L10n.noticeBusy.string : nil))
    }

    @Test("a notice shown again after being dismissed stays for its full time")
    func noticeShownAgainLastsItsFullTime() async throws {
        let viewModel = ChatView.ViewModel.forTesting(provider: StubChatProviding())
        let fullTime = Duration.milliseconds(500)
        let notice = Notice(edge: .top, message: "hi", autoDismiss: fullTime)

        viewModel.present(notice)
        try await Task.sleep(for: .milliseconds(300))
        viewModel.dismissNotice()
        let shownAgain = ContinuousClock.now
        viewModel.present(notice)

        // Measured rather than checked at a set moment: a slow machine only makes the time longer.
        #expect(viewModel.notice == notice)
        try await eventually { viewModel.notice == nil }
        #expect(shownAgain.duration(to: .now) >= fullTime)
    }

    @Test("a send the session expired under goes back in the composer")
    func expiredSendKeepsDraft() async {
        let viewModel = ChatView.ViewModel.forTesting(provider: StubChatProviding(sendFailure: .sessionExpired))
        viewModel.currentMessage = "hi"

        await #expect(throws: ChatView.SessionEnded.self) {
            try await viewModel.send()
        }

        #expect(viewModel.currentMessage == "hi")
    }

    @Test("deleting the visitor's data clears the text they had not sent")
    func deleteClearsDraft() async throws {
        let viewModel = ChatView.ViewModel.forTesting(provider: StubChatProviding())
        viewModel.currentMessage = "my order number is 1234"

        try await viewModel.delete()

        #expect(viewModel.currentMessage.isEmpty)
    }

    @Test("a delete that fails keeps the text the visitor had not sent")
    func failedDeleteKeepsDraft() async {
        let provider = StubChatProviding()
        provider.deleteError = ChatServiceError.transport(.connection(URLError(.timedOut)))
        let viewModel = ChatView.ViewModel.forTesting(provider: provider)
        viewModel.currentMessage = "my order number is 1234"

        await #expect(throws: ChatView.DeletionFailed.self) {
            try await viewModel.delete()
        }

        #expect(viewModel.currentMessage == "my order number is 1234")
    }
}
