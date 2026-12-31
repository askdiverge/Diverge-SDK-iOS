//
//  ChatViewModelFormTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversation
@testable import AIConversationEngine

@Suite("ChatView.ViewModel — form submission")
@MainActor
struct ChatViewModelFormTests {

    private let contact = ConversationForm.contact(ShowContactForm(
        partId: "part_contact_1",
        fields: [
            .init(key: "name", label: "Name", type: .text, required: true),
            .init(key: "email", label: "Email", type: .email, required: true),
            .init(key: "message", label: "Message", type: .textarea, required: true)
        ]
    ))

    @Test("a successful submit collapses the form to the server confirmation")
    func submitSuccess() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            submitAction: { _ in
                SubmitActionResponse(submissionId: "sub_1", confirmationText: "Got it!")
            }
        )
        try await self.show(self.contact, on: provider, in: viewModel)
        self.fillContact(in: viewModel)

        try await viewModel.submitForm(partId: self.contact.partId)

        #expect(self.draft(in: viewModel)?.phase == .submitted(confirmation: "Got it!"))
    }

    @Test("a submit reads the livechat session, since a contact form can route a handover")
    func submitReadsLivechat() async throws {
        let provider = StubChatProviding()
        let service = MockChatService(.init(livechatState: LivechatState(status: .inactive)))
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            submitAction: { _ in SubmitActionResponse(submissionId: "sub_1", confirmationText: nil) },
            livechat: LivechatSession(service: service) { _ in throw CancellationError() }
        )
        viewModel.startLivechat(with: try LivechatFixtures.decoder.decode(
            LivechatConfig.self,
            from: Data(#"{"enabled":true,"configured":true,"availability_status":"live"}"#.utf8)
        ))
        try await eventually { service.livechatSyncCallCount == 1 }
        service.livechatState = LivechatState(status: .waiting)
        try await self.show(self.contact, on: provider, in: viewModel)
        self.fillContact(in: viewModel)

        try await viewModel.submitForm(partId: self.contact.partId)

        try await eventually { viewModel.livechatStatus == .waiting }
    }

    @Test("a transport failure leaves the form editable with a card-level error")
    func submitFailure() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            submitAction: { _ in
                throw ChatServiceError.transport(.http(.unhandled(status: 500, body: Data())))
            }
        )
        try await self.show(self.contact, on: provider, in: viewModel)
        self.fillContact(in: viewModel)

        try await viewModel.submitForm(partId: self.contact.partId)

        #expect(self.draft(in: viewModel)?.phase == .failed(L10n.formSubmitFailed.string))
    }

    @Test("session expiry on submit clears the conversation and its drafts, then rethrows SessionEnded")
    func submitSessionExpired() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            submitAction: { _ in
                throw ChatServiceError.sessionExpired
            }
        )
        try await self.show(self.contact, on: provider, in: viewModel)
        self.fillContact(in: viewModel)

        do {
            try await viewModel.submitForm(partId: self.contact.partId)
            Issue.record("expected SessionEnded")
        } catch {
            // typed throws(SessionEnded)
        }
        #expect(provider.expireCount == 1)
        #expect(viewModel.formModels.isEmpty)
    }

    @Test("a 409 locks the form as already sent instead of offering a resend")
    func submitConflictLocksForm() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            submitAction: { _ in throw ChatServiceError.conflict }
        )
        try await self.show(self.contact, on: provider, in: viewModel)
        self.fillContact(in: viewModel)

        try await viewModel.submitForm(partId: self.contact.partId)

        #expect(self.draft(in: viewModel)?.phase == .submitted(confirmation: L10n.formAlreadySent.string))
    }

    @Test("only the newest bot turn is editable")
    func isFormEditableMatchesLastBot() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(provider: provider)
        let olderID = UUID()
        let newerID = UUID()
        let incoming = [
            Identified(id: olderID, model: [ChatResponse.form(self.contact)]),
            Identified(id: newerID, model: [ChatResponse.text(AttributedString("ok"))])
        ]
        provider.publish(self.snapshot(incoming, streaming: newerID, live: [olderID, newerID]))
        try await eventually { viewModel.snapshot?.streamingTurnID == newerID }
        provider.publish(self.snapshot(incoming, streaming: nil, live: [olderID, newerID]))

        try await eventually { viewModel.snapshot?.streamingTurnID == nil }

        #expect(viewModel.isFormEditable(inBotTurn: newerID))
        #expect(!viewModel.isFormEditable(inBotTurn: olderID))
    }

    @Test("a form restored from history is read-only, even in the newest bot turn")
    func restoredFormIsReadOnly() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(provider: provider)
        let turnID = UUID()
        provider.publish(self.snapshot([Identified(id: turnID, model: [.form(self.contact)])], streaming: nil, live: []))

        try await eventually { viewModel.snapshot?.lastBotTurnID == turnID }

        #expect(!viewModel.isFormEditable(inBotTurn: turnID))
    }

    @Test("a form that arrived live stays fillable when the same chat opens again")
    func liveFormSurvivesReopening() async throws {
        let liveCards = LiveCards()
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(provider: provider, liveCards: liveCards)
        let live = Identified<[ChatResponse]>(model: [.form(self.contact)])
        provider.publish(self.snapshot([live], streaming: nil, live: [live.id]))
        try await eventually { viewModel.isFormEditable(inBotTurn: live.id) }

        // The chat opened again loads the form from history, in a turn with an id of its own.
        let reopenedProvider = StubChatProviding()
        let reopened = ChatView.ViewModel.forTesting(provider: reopenedProvider, liveCards: liveCards)
        let restored = Identified<[ChatResponse]>(model: [.form(self.contact)])
        reopenedProvider.publish(self.snapshot([restored], streaming: nil, live: []))
        try await eventually { reopened.snapshot?.lastBotTurnID == restored.id }

        #expect(reopened.isFormEditable(inBotTurn: restored.id))
    }

    @Test("a reset forgets the forms that arrived live")
    func resetForgetsLiveForms() async throws {
        let liveCards = LiveCards()
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(provider: provider, liveCards: liveCards)
        let live = Identified<[ChatResponse]>(model: [.form(self.contact)])
        provider.publish(self.snapshot([live], streaming: nil, live: [live.id]))
        try await eventually { viewModel.isFormEditable(inBotTurn: live.id) }

        await viewModel.reset()

        #expect(!liveCards.containsCard(in: live.model))
    }

    @Test("client validation blocks the submit without calling the service")
    func validationBlocksSubmit() async throws {
        let called = Box(false)
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            submitAction: { _ in
                called.value = true
                return SubmitActionResponse(submissionId: "x")
            }
        )
        try await self.show(self.contact, on: provider, in: viewModel)

        try await viewModel.submitForm(partId: self.contact.partId)

        #expect(called.value == false)
        #expect(self.draft(in: viewModel)?.fieldErrors.isEmpty == false)
    }

    @Test("submitForm for an unknown partId is a no-op")
    func unknownPartIdNoop() async throws {
        let called = Box(false)
        let viewModel = ChatView.ViewModel.forTesting(
            provider: StubChatProviding(),
            submitAction: { _ in
                called.value = true
                return SubmitActionResponse(submissionId: "x")
            }
        )
        try await viewModel.submitForm(partId: "part_nobody")
        #expect(called.value == false)
    }

    @Test("confirmation precedence: server text, then the marker's inline copy, then the SDK default")
    func confirmationPrecedence() {
        let inline = ConversationForm.custom(ShowForm(
            partId: "p",
            formId: "f",
            name: "F",
            confirmationText: "Inline thanks",
            fields: [.init(key: "a", label: "A", type: .text)],
            minFilledFields: 0
        ))
        #expect(FormSubmissionModel.confirmation(server: "Server thanks", form: inline) == "Server thanks")
        #expect(FormSubmissionModel.confirmation(server: "  \n", form: inline) == "Inline thanks")
        #expect(FormSubmissionModel.confirmation(server: nil, form: inline) == "Inline thanks")
        #expect(FormSubmissionModel.confirmation(server: nil, form: self.contact) == L10n.formSubmittedDefault.string)
    }

    @Test("a submitted form stays submitted when a later snapshot brings it again")
    func submittedDraftSurvivesSnapshots() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            submitAction: { _ in SubmitActionResponse(submissionId: "sub_1", confirmationText: "Got it!") }
        )
        try await self.show(self.contact, on: provider, in: viewModel)
        self.fillContact(in: viewModel)
        try await viewModel.submitForm(partId: self.contact.partId)

        let laterTurn = UUID()
        provider.publish(ConversationSnapshot(
            user: [],
            incoming: [Identified(model: [.form(self.contact)]), Identified(id: laterTurn, model: [])],
            isUserInitiatedConversation: false,
            streamingTurnID: nil,
            liveTurnIDs: [],
            canLoadOlder: false
        ))
        try await eventually { viewModel.snapshot?.lastBotTurnID == laterTurn }

        #expect(self.draft(in: viewModel)?.phase == .submitted(confirmation: "Got it!"))
    }

    @Test("a second submit while the first is in flight does not call the service again")
    func submitIsSingleFlight() async throws {
        let calls = Box(0)
        let gate = AsyncGate()
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            submitAction: { _ in
                calls.value += 1
                await gate.wait()
                return SubmitActionResponse(submissionId: "sub_1")
            }
        )
        try await self.show(self.contact, on: provider, in: viewModel)
        self.fillContact(in: viewModel)

        let first = Task { try await viewModel.submitForm(partId: self.contact.partId) }
        try await eventually { self.draft(in: viewModel)?.isSubmitting == true }
        try await viewModel.submitForm(partId: self.contact.partId)
        await gate.open()
        try await first.value

        #expect(calls.value == 1)
        #expect(self.draft(in: viewModel)?.isSubmitted == true)
    }

    @Test("a form whose reply still streams can't be submitted yet")
    func submitWaitsForStream() async throws {
        let calls = Box(0)
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            submitAction: { _ in
                calls.value += 1
                return SubmitActionResponse(submissionId: "sub_1")
            }
        )
        let turn = Identified<[ChatResponse]>(model: [.form(self.contact), .text(AttributedString("More text"))])
        provider.publish(ConversationSnapshot(
            user: [],
            incoming: [turn],
            isUserInitiatedConversation: false,
            streamingTurnID: turn.id,
            liveTurnIDs: [turn.id],
            canLoadOlder: false
        ))
        try await eventually { viewModel.snapshot?.streamingTurnID == turn.id }
        self.fillContact(in: viewModel)

        try await viewModel.submitForm(partId: self.contact.partId)

        #expect(calls.value == 0)
        #expect(self.draft(in: viewModel)?.phase == .editing)
    }

    @Test("reset drops cached form drafts")
    func resetClearsFormModels() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(provider: provider)
        try await self.show(self.contact, on: provider, in: viewModel)
        viewModel.setFormValue("Jane", for: "name", inForm: self.contact.partId)

        await viewModel.reset()

        #expect(viewModel.formModels.isEmpty)
    }

    @Test("a 401 for a form sent before a reset doesn't end the conversation that replaced it")
    func staleFormExpiryAfterReset() async throws {
        let provider = StubChatProviding()
        let entered = AsyncGate()
        let release = AsyncGate()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            submitAction: { _ in
                await entered.open()
                await release.wait()
                throw ChatServiceError.sessionExpired
            }
        )
        try await self.show(self.contact, on: provider, in: viewModel)
        self.fillContact(in: viewModel)
        let submit = Task { try await viewModel.submitForm(partId: self.contact.partId) }
        await entered.wait()

        await viewModel.reset()
        await release.open()
        try await submit.value

        #expect(provider.expireCount == 0)
        #expect(!viewModel.backgroundSessionEnded)
    }

    @Test("failed reset keeps form drafts")
    func failedResetKeepsDrafts() async throws {
        let provider = StubChatProviding()
        provider.resetError = StubResetError.failed
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            submitAction: { _ in SubmitActionResponse(submissionId: "sub_1", confirmationText: "Got it!") }
        )
        try await self.show(self.contact, on: provider, in: viewModel)
        self.fillContact(in: viewModel)
        try await viewModel.submitForm(partId: self.contact.partId)

        await viewModel.reset()

        #expect(self.draft(in: viewModel)?.phase == .submitted(confirmation: "Got it!"))
        #expect(viewModel.notice?.message == L10n.noticeResetFailed.string)
    }

    // MARK: - Thin custom forms

    @Test("a thin show_form fills in its fields and name from the fetched definition")
    func thinFormHydrates() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            fetchForm: { _ in try Self.definition() }
        )

        try await self.show(self.thinForm, on: provider, in: viewModel)
        try await eventually { viewModel.formModels[self.thinForm.partId]?.hasFields == true }

        let draft = try #require(viewModel.formModels[self.thinForm.partId])
        #expect(draft.form.fields.map(\.key) == ["phone"])
        #expect(draft.form.displayName == "Callback")
        #expect(draft.form.confirmationText == "We'll call you back.")
        #expect(!draft.isHydrating)
    }

    @Test("a form the backend no longer has shows as unavailable, with no retry")
    func thinFormNotFoundIsUnavailable() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            fetchForm: { _ in throw ChatServiceError.notFound }
        )

        try await self.show(self.thinForm, on: provider, in: viewModel)
        try await eventually { viewModel.formModels[self.thinForm.partId]?.isUnavailable == true }

        let draft = try #require(viewModel.formModels[self.thinForm.partId])
        #expect(!draft.hydrationFailed)
        #expect(!draft.isCompletable(offersFileFields: true))
    }

    @Test("a 401 on the definition ends the session: drafts go and the alert is raised")
    func thinFormSessionExpiredEndsSession() async throws {
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            fetchForm: { _ in throw ChatServiceError.sessionExpired }
        )

        // The draft goes as soon as the fetch fails, so wait for the alert flag, not the draft.
        provider.publish(ConversationSnapshot(
            user: [],
            incoming: [Identified(model: [.form(self.thinForm)])],
            isUserInitiatedConversation: false,
            streamingTurnID: nil,
            liveTurnIDs: [],
            canLoadOlder: false
        ))
        try await eventually { viewModel.backgroundSessionEnded }

        #expect(provider.expireCount == 1)
        #expect(viewModel.formModels.isEmpty)
    }

    @Test("a failed definition fetch marks the card failed, and a retry fills it in")
    func thinFormRetriesAfterFailure() async throws {
        let attempts = Box(0)
        let provider = StubChatProviding()
        let viewModel = ChatView.ViewModel.forTesting(
            provider: provider,
            fetchForm: { _ in
                attempts.value += 1
                if attempts.value == 1 { throw ChatServiceError.transport(.http(.unhandled(status: 500, body: Data()))) }
                return try Self.definition()
            }
        )

        try await self.show(self.thinForm, on: provider, in: viewModel)
        try await eventually { viewModel.formModels[self.thinForm.partId]?.hydrationFailed == true }
        viewModel.reloadFormDefinition(partId: self.thinForm.partId)
        try await eventually { viewModel.formModels[self.thinForm.partId]?.hasFields == true }

        #expect(attempts.value == 2)
        #expect(viewModel.formModels[self.thinForm.partId]?.hydrationFailed == false)
    }

    @Test("an unnamed thin form is titled with SDK copy, not its form_id")
    func unnamedThinFormUsesSDKTitle() {
        #expect(ConversationFormView.accessibilityLabel(for: self.thinForm) == L10n.formContactTitle.string)
    }

    // MARK: - Fixtures

    private let thinForm = ConversationForm.custom(ShowForm(
        partId: "part_form_1",
        formId: "callbackForm",
        name: nil,
        fields: [],
        minFilledFields: 0
    ))

    /// The `GET /forms/callbackForm` body the thin-form tests fetch.
    nonisolated private static func definition() throws -> ChatFormDefinition {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(ChatFormDefinition.self, from: Data(#"""
            {"form_id":"callbackForm","name":"Callback","confirmation_text":"We'll call you back.","fields":[{"key":"phone","label":"Phone","type":"tel"}],"min_filled_fields":1}
            """#.utf8))
    }

    /// Publishes a snapshot whose bot turn holds `form`, and waits for the view model's draft.
    private func show(
        _ form: ConversationForm,
        on provider: StubChatProviding,
        in viewModel: ChatView.ViewModel
    ) async throws {
        provider.publish(ConversationSnapshot(
            user: [],
            incoming: [Identified(model: [.form(form)])],
            isUserInitiatedConversation: false,
            streamingTurnID: nil,
            liveTurnIDs: [],
            canLoadOlder: false
        ))
        try await eventually { viewModel.formModels[form.partId] != nil }
    }

    private func snapshot(
        _ incoming: [Identified<[ChatResponse]>],
        streaming: UUID?,
        live: Set<UUID>
    ) -> ConversationSnapshot {
        ConversationSnapshot(
            user: [],
            incoming: incoming,
            isUserInitiatedConversation: false,
            streamingTurnID: streaming,
            liveTurnIDs: live,
            canLoadOlder: false
        )
    }

    private func fillContact(in viewModel: ChatView.ViewModel) {
        viewModel.setFormValue("Jane", for: "name", inForm: self.contact.partId)
        viewModel.setFormValue("jane@example.com", for: "email", inForm: self.contact.partId)
        viewModel.setFormValue("Help", for: "message", inForm: self.contact.partId)
    }

    private func draft(in viewModel: ChatView.ViewModel) -> FormSubmissionModel? {
        viewModel.formModels[self.contact.partId]
    }
}

private enum StubResetError: Error {
    case failed
}

private final class Box<Value>: @unchecked Sendable {
    var value: Value
    init(_ value: Value) { self.value = value }
}
