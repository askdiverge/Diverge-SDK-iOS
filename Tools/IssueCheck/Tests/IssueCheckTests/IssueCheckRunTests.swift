//
//  IssueCheckRunTests.swift
//  IssueCheckTests
//

import Foundation
import Testing
@testable import IssueCheck

/// Runs the check against ``RecordingTransport``; no process is started and no server is
/// involved.
@Suite("IssueCheck — checking issues")
struct IssueCheckRunTests {

    private static let repository = "askdiverge/Diverge-SDK-iOS"
    private static let root = "repos/askdiverge/Diverge-SDK-iOS"

    @Test("without --apply the check reads the issue and writes nothing")
    func printOnlyMakesNoWrites() throws {
        let transport = makeSUT(issue: IssueJSON.issue(number: 4, title: "crash"))

        try IssueCheck.check(issue: 4, apply: false, github: self.client(transport))

        #expect(transport.writes.isEmpty)
        #expect(transport.requests.map(\.path) == ["\(Self.root)/issues/4"])
    }

    @Test("a new issue gets its form's areas and needs-triage, and a comment for what it is missing")
    func newIssueIsLabeledAndTold() throws {
        let transport = makeSUT(issue: IssueJSON.issue(number: 4, title: "crash", body: IssueJSON.bugBody(area: "ui, engine")))

        try IssueCheck.check(issue: 4, apply: true, github: self.client(transport))

        let writes = transport.writes
        #expect(writes.map(\.method) == ["POST", "POST"])
        #expect(writes.map(\.path) == ["\(Self.root)/issues/4/labels", "\(Self.root)/issues/4/comments"])
        #expect(try writes[0].decoded([String: [String]].self) == ["labels": ["area: ui", "area: engine", "needs-triage"]])
        let comment = try #require(try writes[1].decoded([String: String].self)["body"])
        #expect(comment == IssueCheck.commentBody(
            ["Write a title of 10 to 100 characters that says what is wrong or needed.", "Start the title with a capital letter."],
            repository: Self.repository
        ))
    }

    @Test("a triaged issue that follows the contract loses needs-triage and gets no comment")
    func triagedIssueLosesNeedsTriage() throws {
        let transport = makeSUT(issue: IssueJSON.issue(number: 4, labels: ["area: ui", "needs-triage"], priority: "High"))

        try IssueCheck.check(issue: 4, apply: true, github: self.client(transport))

        #expect(transport.writes == [
            .init(method: "DELETE", path: "\(Self.root)/issues/4/labels/needs-triage", body: nil)
        ])
    }

    @Test("the check's own comment is deleted once nothing is missing")
    func commentIsDeletedWhenFixed() throws {
        let stale = IssueJSON.comment(id: 90, body: IssueCheck.commentBody(["Old."], repository: Self.repository))
        let transport = makeSUT(
            issue: IssueJSON.issue(number: 4, labels: ["area: ui", "needs-triage"]),
            comments: [IssueJSON.comment(id: 80, body: "Thanks!", authorType: "User"), stale]
        )

        try IssueCheck.check(issue: 4, apply: true, github: self.client(transport))

        #expect(transport.writes == [.init(method: "DELETE", path: "\(Self.root)/issues/comments/90", body: nil)])
    }

    @Test("the check's comment is rewritten when the problems change and left alone when they have not")
    func commentIsUpdatedOnlyWhenDifferent() throws {
        let current = IssueCheck.commentBody(["Start the title with a capital letter."], repository: Self.repository)
        let issue = IssueJSON.issue(number: 4, title: "chat opens blank on launch", labels: ["area: ui", "needs-triage"])
        let outdated = makeSUT(issue: issue, comments: [IssueJSON.comment(id: 90, body: IssueCheck.commentBody(["Old."], repository: Self.repository))])
        let upToDate = makeSUT(issue: issue, comments: [IssueJSON.comment(id: 90, body: current)])

        try IssueCheck.check(issue: 4, apply: true, github: self.client(outdated))
        try IssueCheck.check(issue: 4, apply: true, github: self.client(upToDate))

        #expect(outdated.writes.map(\.method) == ["PATCH"])
        #expect(outdated.writes.first?.path == "\(Self.root)/issues/comments/90")
        #expect(try outdated.writes.first?.decoded([String: String].self) == ["body": current])
        #expect(upToDate.writes.isEmpty)
    }

    @Test("a person's comment that starts with the marker is not taken for the check's own")
    func onlyBotCommentsAreReused() throws {
        let issue = IssueJSON.issue(number: 4, title: "chat opens blank on launch", labels: ["area: ui", "needs-triage"])
        let copied = IssueJSON.comment(id: 70, body: IssueCheck.commentBody(["Old."], repository: Self.repository), authorType: "User")
        let transport = makeSUT(issue: issue, comments: [copied])

        try IssueCheck.check(issue: 4, apply: true, github: self.client(transport))

        #expect(transport.writes.map(\.method) == ["POST"])
        #expect(transport.writes.first?.path == "\(Self.root)/issues/4/comments")
    }

    @Test("pull requests and closed issues are read and left alone", arguments: [
        IssueJSON.issue(number: 4, title: "crash", isPullRequest: true),
        IssueJSON.issue(number: 4, title: "crash", state: "closed")
    ])
    func skipsWhatIsNotAnOpenIssue(json: String) throws {
        let transport = makeSUT(issue: json)

        try IssueCheck.check(issue: 4, apply: true, github: self.client(transport))

        #expect(transport.writes.isEmpty)
    }

    @Test("a sweep checks the needs-triage queue without its pull requests, goes on past a failing issue and then fails")
    func sweepContinuesPastFailure() throws {
        let queue = "\(Self.root)/issues?state=open&labels=needs-triage&per_page=100"
        let transport = RecordingTransport(
            responses: [
                queue: IssueJSON.array([
                    IssueJSON.issue(number: 9, isPullRequest: true),
                    IssueJSON.issue(number: 8, labels: ["area: ui", "needs-triage"]),
                    IssueJSON.issue(number: 7, labels: ["area: ui", "needs-triage"])
                ]),
                "\(Self.root)/issues/7": IssueJSON.issue(number: 7, labels: ["area: ui", "needs-triage"], priority: "Low"),
                "\(Self.root)/issues/7/comments?per_page=100": "[]"
            ],
            failing: ["\(Self.root)/issues/8"]
        )

        #expect(throws: GitHubError.sweep(failed: 1)) {
            try IssueCheck.check(issue: nil, apply: true, github: self.client(transport))
        }
        #expect(transport.requests.map(\.path).contains("\(Self.root)/issues/9") == false)
        #expect(transport.writes == [
            .init(method: "DELETE", path: "\(Self.root)/issues/7/labels/needs-triage", body: nil)
        ])
    }

    /// A transport that serves `issue` as issue 4 with `comments` on it.
    private func makeSUT(issue: String, comments: [String] = []) -> RecordingTransport {
        RecordingTransport(responses: [
            "\(Self.root)/issues/4": issue,
            "\(Self.root)/issues/4/comments?per_page=100": IssueJSON.array(comments)
        ])
    }

    private func client(_ transport: RecordingTransport) -> GitHubClient {
        GitHubClient(repository: Self.repository, transport: transport)
    }
}
