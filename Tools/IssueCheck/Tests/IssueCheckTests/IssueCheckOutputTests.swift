//
//  IssueCheckOutputTests.swift
//  IssueCheckTests
//

import Testing
@testable import IssueCheck

@Suite("IssueCheck — comment and request paths")
struct IssueCheckOutputTests {

    @Test("the comment starts with the marker a later run finds, then links the guide and lists each problem")
    func commentBody() {
        let body = IssueCheck.commentBody(["First.", "Second."], repository: "askdiverge/Diverge-SDK-iOS")

        #expect(body == """
        <!-- issue-contract -->
        This issue does not follow the [issue format](https://github.com/askdiverge/Diverge-SDK-iOS/blob/main/Docs/ops/issues.md) yet:

        - First.
        - Second.

        Editing the issue checks it again, and this comment goes away once nothing is missing.
        """)
    }

    @Test("label names become single path segments", arguments: [
        ("area: ui", "area%3A%20ui"),
        ("needs-triage", "needs-triage"),
        ("a/b", "a%2Fb")
    ])
    func pathSegment(name: String, expected: String) {
        #expect(GitHubClient.pathSegment(name) == expected)
    }
}
