//
//  BannersControllerTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversation
@testable import AIConversationEngine

@Suite("BannersController — loading and dismissing")
@MainActor
struct BannersControllerTests {

    @Test("a load asks for the visitor's page and shows what comes back, in order")
    func loadsForPage() async throws {
        let pages = Recorder<String?>()
        let sut = Self.makeSUT(page: "/sale") { page in
            pages.record(page)
            return [Self.banner("2"), Self.banner("1")]
        }

        sut.load()

        try await eventually { sut.visible.map(\.id) == ["2", "1"] }
        #expect(pages.values == ["/sale"])
    }

    @Test("a failed load leaves the banners as they are, a 401 included")
    func failureKeepsBanners() async throws {
        let calls = Recorder<Bool>()
        let sut = Self.makeSUT(page: "/sale") { _ in
            calls.record(true)
            if calls.count > 1 { throw ChatServiceError.sessionExpired }
            return [Self.banner("1")]
        }
        sut.load()
        try await eventually { sut.visible.count == 1 }

        sut.load()
        try await eventually { calls.count == 2 }
        try await Task.sleep(for: .milliseconds(20))

        #expect(sut.visible.map(\.id) == ["1"])
    }

    @Test("the banners of another page go before the new page's arrive")
    func otherPageClears() async throws {
        let page = Recorder<String>()
        let gate = AsyncGate()
        page.record("/sale")
        let sut = BannersController(
            dismissed: DismissedBanners(),
            pageContext: { page.values.last },
            fetchBanners: { page in
                if page == "/shoes" { await gate.wait() }
                return [Self.banner(page ?? "")]
            }
        )
        sut.load()
        try await eventually { sut.visible.map(\.id) == ["/sale"] }

        page.record("/shoes")
        sut.load()

        try await eventually { sut.visible.isEmpty }
        await gate.open()
        try await eventually { sut.visible.map(\.id) == ["/shoes"] }
    }

    @Test("a move between pages the host describes in words keeps the banners up")
    func describedPagesCountAsOne() async throws {
        let page = Recorder<String>()
        let requested = Recorder<String?>()
        let gate = AsyncGate()
        page.record("PDP · Shoes A")
        let sut = BannersController(
            dismissed: DismissedBanners(),
            pageContext: { page.values.last },
            fetchBanners: { page in
                requested.record(page)
                if requested.count > 1 { await gate.wait() }
                return [Self.banner("1")]
            }
        )
        sut.load()
        try await eventually { sut.visible.count == 1 }

        page.record("PDP · Shoes B")
        sut.load()
        try await eventually { requested.count == 2 }

        #expect(sut.visible.map(\.id) == ["1"])
        #expect(requested.values == [nil, nil])
        await gate.open()
    }

    @Test("a dismissed banner stays away for the next chat, until its content changes")
    func dismissalOutlivesChat() async throws {
        let dismissed = DismissedBanners()
        let first = Self.makeSUT(dismissed: dismissed) { _ in [Self.banner("1"), Self.banner("2")] }
        first.load()
        try await eventually { first.visible.count == 2 }

        first.dismiss(Self.banner("1"))
        #expect(first.visible.map(\.id) == ["2"])

        let second = Self.makeSUT(dismissed: dismissed) { _ in [Self.banner("1"), Self.banner("2")] }
        second.load()
        try await eventually { second.visible.map(\.id) == ["2"] }

        let edited = Self.makeSUT(dismissed: dismissed) { _ in [Self.banner("1", message: "New text")] }
        edited.load()
        try await eventually { edited.visible.map(\.id) == ["1"] }
    }

    @Test("the strip's copy exists in every locale")
    func copyIsLocalised() throws {
        try StringCatalog.expectKeysInEveryLocale(["banner.dismiss", "banner.linkHint"])
    }

    private static func makeSUT(
        page: String? = nil,
        dismissed: DismissedBanners = DismissedBanners(),
        fetchBanners: @escaping BannersController.Fetcher
    ) -> BannersController {
        BannersController(dismissed: dismissed, pageContext: { page }, fetchBanners: fetchBanners)
    }

    nonisolated private static func banner(_ id: String, message: String = "Free shipping") -> ChatBanner {
        ChatBanner(
            id: id, message: message, backgroundColor: nil, textColor: nil,
            ctaUrl: nil, ctaLabel: nil, ctaStyle: nil, dismissible: true
        )
    }
}
