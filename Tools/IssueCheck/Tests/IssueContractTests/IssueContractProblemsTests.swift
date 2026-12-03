//
//  IssueContractProblemsTests.swift
//  IssueContractTests
//

import Foundation
import Testing
import IssueContract

@Suite("IssueContract — problems")
struct IssueContractProblemsTests {

    private static let bugBody = """
    ### What happened

    The chat opens blank.

    ### What should have happened

    The greeting shows.

    ### SDK version

    1.1.1

    ### iOS version and device

    iOS 26.1 on iPhone 16

    ### Xcode version

    _No response_

    ### Impact

    A workaround exists

    ### Area

    ui
    """

    @Test("a bug opened from its form follows every rule")
    func formBugHasNoProblems() {
        let problems = IssueContract.problems(of: makeSUT())

        #expect(problems.isEmpty)
    }

    @Test("an issue without a known type is asked to set one, and its sections are not checked")
    func missingTypeIsReported() {
        let problems = IssueContract.problems(of: makeSUT(body: "### Area\n\nui", type: nil))

        #expect(problems == [
            "This issue has no type yet. Diverge sets it at triage; next time, open the issue from its Bug report, Feature request or Task form, which sets it."
        ])
    }

    @Test("titles that are short, lower-case or tagged are each reported", arguments: [
        ("Crash", "Write a title of 10 to 100 characters that says what is wrong or needed."),
        ("chat opens blank on launch", "Start the title with a capital letter."),
        ("[Bug] Chat opens blank", "Keep the title a plain description: the type, area and priority are set on the issue, not written in the title."),
        ("Chat opens blank (high prio)", "Keep the title a plain description: the type, area and priority are set on the issue, not written in the title."),
        ("URGENT chat opens blank", "Keep the title a plain description: the type, area and priority are set on the issue, not written in the title."),
        ("Urgent: chat opens blank", "Keep the title a plain description: the type, area and priority are set on the issue, not written in the title."),
        ("xcodebuild fails with the 6.2 toolchain", "Start the title with a capital letter.")
    ])
    func titleRules(title: String, expected: String) {
        let problems = IssueContract.problems(of: makeSUT(title: title))

        #expect(problems.contains(expected))
    }

    @Test("titles led by a product name or code, and titles of exactly 10 or 100 characters, pass", arguments: [
        "iOS 26.1: chat opens blank",
        "iPhone 16 layout clips the composer",
        "setMetadata drops nested arrays",
        "`AIChat` leaks its view model",
        "聊天界面在首次启动时显示空白页面",
        "تظهر شاشة المحادثة فارغة عند التشغيل",
        "setMetadata(priority:) drops the value",
        "[String: Any] metadata is rejected",
        "Urgent banner is clipped on iPad",
        "Ten chars!",
        String(repeating: "A", count: 100)
    ])
    func acceptedTitles(title: String) {
        let problems = IssueContract.problems(of: makeSUT(title: title))

        #expect(problems.isEmpty)
    }

    @Test("a title one character past either length bound is reported", arguments: ["Nine char", String(repeating: "A", count: 101)])
    func titleLengthBounds(title: String) {
        let problems = IssueContract.problems(of: makeSUT(title: title))

        #expect(problems == ["Write a title of 10 to 100 characters that says what is wrong or needed."])
    }

    @Test("a required section left empty is named; an empty optional one is not")
    func missingRequiredSectionIsNamed() {
        let body = Self.bugBody.replacingOccurrences(of: "1.1.1", with: "_No response_")

        let problems = IssueContract.problems(of: makeSUT(body: body))

        #expect(problems == ["Fill in the \"### SDK version\" section of the Bug form."])
    }

    @Test("a heading or a fenced form label inside an answer stays part of that answer")
    func headingsInsideAnswersAreKept() {
        let body = Self.bugBody.replacingOccurrences(
            of: "The chat opens blank.",
            with: "## Summary\n\nThe chat opens blank.\n\n```\n### Area\nlog output\n```"
        )

        let problems = IssueContract.problems(of: makeSUT(body: body))

        #expect(problems.isEmpty)
        #expect(IssueContract.formAreas(in: body) == ["area: ui"])
    }

    @Test("a form label pasted into an earlier answer does not replace the form's own section")
    func lastFormLabelWins() {
        let body = Self.bugBody.replacingOccurrences(
            of: "The chat opens blank.",
            with: "The chat opens blank.\n\n### Area\n\nfrom another issue"
        )

        #expect(IssueContract.problems(of: makeSUT(body: body)).isEmpty)
        #expect(IssueContract.formAreas(in: body) == ["area: ui"])
    }

    @Test("an issue with no area asks for one; an area label alone is enough")
    func areaRule() {
        let body = Self.bugBody.replacingOccurrences(of: "### Area\n\nui", with: "")

        let withoutArea = IssueContract.problems(of: makeSUT(body: body))
        let withLabel = IssueContract.problems(of: makeSUT(body: body, labels: ["area: docs"]))

        #expect(withoutArea.count == 1)
        #expect(withoutArea.first?.hasPrefix("Choose at least one area") == true)
        #expect(withLabel.isEmpty)
    }

    private func makeSUT(
        title: String = "Chat opens blank on first launch",
        body: String = Self.bugBody,
        type: String? = "Bug",
        labels: [String] = []
    ) -> IssueSnapshot {
        IssueSnapshot(title: title, body: body, type: type, labels: labels, priority: nil)
    }
}
