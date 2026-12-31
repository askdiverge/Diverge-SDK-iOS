//
//  ChatViewModelOpeningTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversation
@testable import AIConversationEngine

/// Opening the chat over a real ``ChatProvider``, with `/config` and history stubbed at the
/// `URLSession`. ``ScriptedURLProtocol`` intercepts before the network, so no server is involved.
@Suite("ChatView.ViewModel — opening")
@MainActor
struct ChatViewModelOpeningTests {

    @Test("a first history page that fails opens on the greeting, says so, and can be asked for again")
    func failedFirstPageOpensOnGreeting() async throws {
        let viewModel = Self.makeSUT(history: .init(status: 500))

        await viewModel.start()

        #expect(viewModel.phase == .ready)
        #expect(viewModel.notice?.message == L10n.noticeHistoryLoadFailed.string)
        try await eventually { viewModel.snapshot?.turns.map(\.model) == [Self.greeting] }
        #expect(viewModel.snapshot?.canLoadOlder == true)
    }

    @Test("a 401 on the first history page opens on the greeting, with nothing to load, and says the session ended")
    func expiredFirstPageOpensOnGreeting() async throws {
        let viewModel = Self.makeSUT(history: .init(status: 401))

        await viewModel.start()

        #expect(viewModel.phase == .ready)
        #expect(viewModel.notice == nil)
        #expect(viewModel.backgroundSessionEnded)
        try await eventually { viewModel.snapshot?.turns.map(\.model) == [Self.greeting] }
        #expect(viewModel.snapshot?.canLoadOlder == false)
    }

    @Test("opening the chat sends the metadata set before it")
    func openingSendsQueuedMetadata() async throws {
        let queue = SessionMetadataQueue()
        let patcher = ScriptedPatcher(failures: [:], gate: nil)
        let metadata = SessionMetadataPatchRequest(metadata: ["storeSlug": .string("demo-store")], signedMetadata: nil)
        let viewModel = Self.makeSUT(history: .init(status: 500), sessionMetadata: queue, patcher: patcher)
        queue.enqueue(metadata)

        await viewModel.start()

        try await eventually { patcher.sent == [metadata] }
    }

    @Test("the chat draws in the host's font family and does not download the chatbot's")
    func hostFontReplacesChatbotFont() async {
        let (viewModel, script) = Self.makeSUT(fontFamily: "Helvetica Neue")

        await viewModel.start()

        #expect(viewModel.phase == .ready)
        #expect(viewModel.appearance.fontFamily == "Helvetica Neue")
        #expect(!script.requests.contains { $0.url == Self.fontURL })
    }

    @Test("the error screen draws in the host's font family when the chat can't open")
    func hostFontOnErrorScreen() async {
        let (service, _) = ChatServiceFixtures.makeSUT(responses: [.init(status: 500)])
        let viewModel = Self.makeViewModel(
            service: service,
            fontFamily: "Helvetica Neue",
            dependencies: .live(service: service)
        )

        await viewModel.start()

        #expect(viewModel.phase == .failed)
        #expect(viewModel.appearance.fontFamily == "Helvetica Neue")
    }

    @Test("without a host font the chat asks for the chatbot's, and draws in the system font when it fails")
    func chatbotFontIsTheDefault() async {
        let (viewModel, script) = Self.makeSUT(fontFamily: nil)

        await viewModel.start()

        #expect(viewModel.phase == .ready)
        #expect(viewModel.appearance.fontFamily == nil)
        #expect(script.requests.contains { $0.url == Self.fontURL })
    }

    @Test("opening the chat asks for the banners of the host's page, and coming back on screen asks again")
    func loadsBanners() async throws {
        let pages = Recorder<String?>()
        let viewModel = Self.makeSUT(contextProvider: { "/sale" }, fetchBanners: { page in
            pages.record(page)
            return []
        })
        await viewModel.setVisible(true)

        await viewModel.start()
        try await eventually { pages.values == ["/sale"] }

        await viewModel.setVisible(false)
        await viewModel.setVisible(true)
        try await eventually { pages.values == ["/sale", "/sale"] }
    }

    @Test("without the banners feature the chat never asks for them")
    func bannersSwitchedOff() async throws {
        let pages = Recorder<String?>()
        let viewModel = Self.makeSUT(
            contextProvider: { "/sale" },
            features: Set(AIChat.Feature.allCases).subtracting([.banners]),
            fetchBanners: { page in
                pages.record(page)
                return []
            }
        )

        await viewModel.start()
        await viewModel.setVisible(false)
        await viewModel.setVisible(true)
        try await Task.sleep(for: .milliseconds(20))

        #expect(viewModel.phase == .ready)
        #expect(pages.count == 0)
    }
}

private extension ChatViewModelOpeningTests {

    static let greeting = ConversationSnapshot.Turn.bot([.text(AttributedString("Hi"))])

    static let fontURL = URL(string: "https://example.com/font.ttf")

    /// A view model whose `/config` succeeds and whose every later request fails, with the requests
    /// it sent.
    static func makeSUT(fontFamily: String?) -> (ChatView.ViewModel, ScriptedURLProtocol.Script) {
        let (service, script) = ChatServiceFixtures.makeSUT(responses: [
            .init(body: Data(Self.config.utf8)), .init(status: 500)
        ])
        let viewModel = Self.makeViewModel(service: service, fontFamily: fontFamily, dependencies: .live(service: service))
        return (viewModel, script)
    }

    /// A view model whose `/config` succeeds and whose every later request, history included,
    /// gets `history`. A failing `history` also fails the font fetch, which the chat opens without.
    /// Metadata queued in `sessionMetadata` goes through `patcher`.
    static func makeSUT(
        history: ScriptedURLProtocol.Response,
        sessionMetadata: SessionMetadataQueue = SessionMetadataQueue(),
        patcher: ScriptedPatcher = ScriptedPatcher(failures: [:], gate: nil)
    ) -> ChatView.ViewModel {
        let (service, _) = ChatServiceFixtures.makeSUT(responses: [.init(body: Data(Self.config.utf8)), history])
        var dependencies = ChatView.ViewModel.Dependencies.live(service: service)
        dependencies.patchSessionMetadata = patcher.patch
        return Self.makeViewModel(
            service: service,
            fontFamily: nil,
            sessionMetadata: sessionMetadata,
            dependencies: dependencies
        )
    }

    /// A view model that opens without history and loads its banners through `fetchBanners`.
    static func makeSUT(
        contextProvider: @escaping @Sendable () async -> String?,
        features: Set<AIChat.Feature> = Set(AIChat.Feature.allCases),
        fetchBanners: @escaping BannersController.Fetcher
    ) -> ChatView.ViewModel {
        let (service, _) = ChatServiceFixtures.makeSUT(responses: [
            .init(body: Data(Self.config.utf8)), .init(status: 500)
        ])
        var dependencies = ChatView.ViewModel.Dependencies.live(service: service)
        dependencies.fetchBanners = fetchBanners
        return Self.makeViewModel(
            service: service,
            contextProvider: contextProvider,
            features: features,
            fontFamily: nil,
            dependencies: dependencies
        )
    }

    static func makeViewModel(
        service: ChatService,
        contextProvider: (@Sendable () async -> String?)? = nil,
        features: Set<AIChat.Feature> = Set(AIChat.Feature.allCases),
        fontFamily: String?,
        sessionMetadata: SessionMetadataQueue = SessionMetadataQueue(),
        dependencies: ChatView.ViewModel.Dependencies
    ) -> ChatView.ViewModel {
        ChatView.ViewModel(
            service: service,
            contextProvider: contextProvider,
            conversationFlow: .topDown,
            attachments: .disabled,
            features: features,
            fontFamily: fontFamily,
            onClose: nil,
            onLivechatSessionChange: nil,
            conversationRatingMode: .enabled,
            ratingSession: RatingSession(),
            liveCards: LiveCards(),
            dismissedBanners: DismissedBanners(),
            sessionMetadata: sessionMetadata,
            dependencies: dependencies
        )
    }

    static let config = """
    {
      "display": {
        "name": "Bot",
        "avatar": { "url": null },
        "welcome_message": "Hi",
        "subtitle": null,
        "privacy_policy_url": "https://example.com/privacy"
      },
      "theme": {
        "brand": { "primary_color": "#000000" },
        "surface": { "background_color": "#FFFFFF", "muted_text_color": "#666666" },
        "header": {
          "alignment": "center",
          "logo": { "url": null },
          "button": { "background_color": "#EEEEEE", "icon_color": "#111111" }
        },
        "messages": {
          "assistant": {
            "background_color": "#F3F4F6",
            "text_color": "#111111",
            "thinking_border_gradient": ["#FFFFFF", "#000000"]
          },
          "user": { "background_color": "#4F46E5", "text_color": "#FFFFFF" }
        },
        "input": {
          "text_color": "#111111",
          "placeholder_color": "#999999",
          "send_button": {}
        },
        "product_card": { "discount_price_color": "#CC0000" },
        "font": {
          "ios": {
            "asset_url": "https://example.com/font.ttf",
            "sha256": "opening-tests-font",
            "format": "ttf"
          }
        }
      }
    }
    """
}
