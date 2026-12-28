//
//  IssueContractLabelTests.swift
//  IssueContractTests
//

import Testing
import IssueContract

@Suite("IssueContract — label changes")
struct IssueContractLabelTests {

    @Test("the form's areas and needs-triage are added to a new issue, each once")
    func newIssueGetsAreasAndTriage() {
        let changes = IssueContract.labelChanges(for: makeSUT(area: "Networking, ui, networking, widget"))

        #expect(changes == LabelChanges(add: ["area: networking", "area: ui", "needs-triage"], remove: []))
    }

    @Test("needs-triage comes off once the priority is set")
    func triagedIssueLosesNeedsTriage() {
        let changes = IssueContract.labelChanges(
            for: makeSUT(area: "ui", labels: ["area: ui", "needs-triage"], priority: "High")
        )

        #expect(changes == LabelChanges(add: [], remove: ["needs-triage"]))
    }

    @Test("an issue whose labels already match changes nothing")
    func matchingIssueIsLeftAlone() {
        let changes = IssueContract.labelChanges(for: makeSUT(area: "docs", labels: ["area: docs", "needs-triage"]))

        #expect(changes == LabelChanges(add: [], remove: []))
    }

    @Test("once an issue has an area label, triage owns the areas and the form's are not re-added")
    func triagedAreasStay() {
        let changes = IssueContract.labelChanges(for: makeSUT(area: "ui", labels: ["area: engine"], priority: "Low"))

        #expect(changes == LabelChanges(add: [], remove: []))
    }

    @Test("the label names GitHub stores are pinned")
    func labelNames() {
        #expect(IssueContract.labels.map(\.name) == [
            "area: ui",
            "area: engine",
            "area: networking",
            "area: sample",
            "area: docs",
            "area: infrastructure",
            "needs-triage"
        ])
    }

    private func makeSUT(area: String, labels: [String] = [], priority: String? = nil) -> IssueSnapshot {
        IssueSnapshot(
            title: "Chat opens blank on first launch",
            body: "### The work\n\nUpdate.\n\n### Area\n\n\(area)",
            type: "Task",
            labels: labels,
            priority: priority
        )
    }
}
