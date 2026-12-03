//
//  GitHubIssueTests.swift
//  IssueCheckTests
//

import Foundation
import Testing
import IssueContract
@testable import IssueCheck

/// Decodes REST issue JSON literals shaped like GitHub's responses; no server is involved.
@Suite("GitHubIssue — decoding and snapshot")
struct GitHubIssueTests {

    @Test("the Priority field's chosen option becomes the snapshot's priority")
    func readsPriorityField() throws {
        let issue = try makeSUT("""
        {"number": 4, "title": "Chat opens blank on launch", "body": null, "state": "open",
         "labels": [{"name": "area: ui", "color": "1d76db", "description": null}],
         "type": {"name": "Bug"},
         "issue_field_values": [
           {"issue_field_id": 1, "issue_field_name": "Start date", "data_type": "date", "value": "2026-12-01"},
           {"issue_field_id": 2, "issue_field_name": "Priority", "data_type": "single_select",
            "single_select_option": {"id": 9, "name": "High", "color": "red"}, "value": 9}
         ]}
        """)

        #expect(issue.isOpenIssue)
        #expect(issue.snapshot == IssueSnapshot(
            title: "Chat opens blank on launch",
            body: "",
            type: "Bug",
            labels: ["area: ui"],
            priority: "High"
        ))
    }

    @Test("an issue without fields or type reads as untriaged and untyped")
    func missingFieldsReadAsNil() throws {
        let issue = try makeSUT("""
        {"number": 5, "title": "Docs", "body": "### The work", "state": "open", "labels": [], "type": null}
        """)

        #expect(issue.snapshot.priority == nil)
        #expect(issue.snapshot.type == nil)
    }

    @Test("pull requests and closed issues are skipped", arguments: [
        #"{"number": 6, "title": "PR", "state": "open", "labels": [], "pull_request": {"url": "https://api.github.com/x"}}"#,
        #"{"number": 7, "title": "Closed", "state": "closed", "labels": []}"#
    ])
    func skipsPullRequestsAndClosedIssues(json: String) throws {
        let issue = try makeSUT(json)

        #expect(!issue.isOpenIssue)
    }

    private func makeSUT(_ json: String) throws -> GitHubIssue {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        return try decoder.decode(GitHubIssue.self, from: Data(json.utf8))
    }
}
