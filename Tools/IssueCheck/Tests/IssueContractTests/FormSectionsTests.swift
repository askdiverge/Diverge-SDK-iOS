//
//  FormSectionsTests.swift
//  IssueContractTests
//

import Testing
import IssueContract

@Suite("FormSections — reading a form-written body")
struct FormSectionsTests {

    @Test("each heading maps to the trimmed text up to the next heading")
    func readsAnswersUnderHeadings() {
        let sections = makeSUT("""
        ### What happened

        The composer stays hidden.
        It returns after a rotation.

        ### Area

        ui, networking
        """)

        #expect(sections["What happened"] == "The composer stays hidden.\nIt returns after a rotation.")
        #expect(sections["Area"] == "ui, networking")
        #expect(sections["Impact"] == nil)
    }

    @Test("an empty answer, GitHub's no-response marker and a missing heading are unanswered")
    func detectsUnansweredSections() {
        let sections = makeSUT("### Xcode version\n\n_No response_\n\n### Requested by\n\n\n### The need\n\nTheming")

        #expect(!sections.isAnswered("Xcode version"))
        #expect(!sections.isAnswered("Requested by"))
        #expect(!sections.isAnswered("Urgency"))
        #expect(sections.isAnswered("The need"))
    }

    @Test("CRLF line endings and deeper headings read like the form's own output")
    func acceptsCRLFAndDeeperHeadings() {
        let sections = makeSUT("#### SDK version\r\n\r\n1.1.1\r\n## Area\r\nui")

        #expect(sections["SDK version"] == "1.1.1")
        #expect(sections["Area"] == "ui")
    }

    @Test("a hash run without a following space is text, not a heading")
    func ignoresHashesWithoutSpace() {
        let sections = makeSUT("### The work\n\n##not-a-heading\n#1 first")

        #expect(sections["The work"] == "##not-a-heading\n#1 first")
    }

    @Test("form labels match case-insensitively and the last of two equal labels wins")
    func labelLookupIsForgiving() {
        let sections = makeSUT("### area\n\nui\n\n### Area\n\ndocs")

        #expect(sections["Area"] == "docs")
        #expect(IssueContract.formAreas(in: "### area\n\nui") == ["area: ui"])
    }

    @Test("a heading that is not a form label is text in the answer above it")
    func otherHeadingsAreText() {
        let sections = makeSUT("### The work\n\n## Steps\n\n1. Update\n\n### Notes\n\nNone")

        #expect(sections["The work"] == "## Steps\n\n1. Update\n\n### Notes\n\nNone")
        #expect(sections["Steps"] == nil)
    }

    private func makeSUT(_ body: String) -> FormSections {
        FormSections(body: body)
    }
}
