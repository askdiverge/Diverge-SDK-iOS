//
//  IssueCheckLabelsTests.swift
//  IssueCheckTests
//

import Foundation
import Testing
import IssueContract
@testable import IssueCheck

/// Runs the labels command against ``RecordingTransport``; no server is involved.
@Suite("IssueCheck — syncing labels")
struct IssueCheckLabelsTests {

    private static let path = "repos/askdiverge/Diverge-SDK-iOS/labels"

    @Test("missing labels are created, changed ones updated, matching and unrelated ones left alone")
    func appliesOnlyDifferences() throws {
        let transport = makeSUT(existing: self.contractLabels(dropping: "area: docs", recolouring: "needs-triage"))

        try IssueCheck.syncLabels(apply: true, github: self.client(transport))

        let writes = transport.writes
        #expect(writes.map(\.method) == ["POST", "PATCH"])
        #expect(writes.map(\.path) == [Self.path, "\(Self.path)/needs-triage"])
        #expect(try writes[0].decoded([String: String].self) == [
            "name": "area: docs", "color": "1d76db", "description": "README, DocC and the integration guides"
        ])
        #expect(try writes[1].decoded([String: String].self) == [
            "color": "ededed", "description": "Waiting for Diverge to set a priority"
        ])
    }

    @Test("without --apply nothing is written")
    func printOnlyMakesNoWrites() throws {
        let transport = makeSUT(existing: [])

        try IssueCheck.syncLabels(apply: false, github: self.client(transport))

        #expect(transport.writes.isEmpty)
    }

    private func makeSUT(existing: [String]) -> RecordingTransport {
        RecordingTransport(responses: ["\(Self.path)?per_page=100": IssueJSON.array(existing)])
    }

    private func client(_ transport: RecordingTransport) -> GitHubClient {
        GitHubClient(repository: "askdiverge/Diverge-SDK-iOS", transport: transport)
    }

    /// The repository's labels as the API lists them: the contract's set without `dropping`,
    /// with `recolouring` in another colour, plus one label outside the contract.
    private func contractLabels(dropping: String, recolouring: String) -> [String] {
        let contract = IssueContract.labels.filter { $0.name != dropping }.map { label in
            let color = label.name == recolouring ? "ffffff" : label.color
            return #"{"name":"\#(label.name)","color":"\#(color)","description":"\#(label.description)"}"#
        }
        return contract + [#"{"name":"accessibility","color":"f143ab","description":null}"#]
    }
}
