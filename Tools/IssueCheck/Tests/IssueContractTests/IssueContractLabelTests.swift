//
//  IssueContractLabelTests.swift
//  IssueContractTests
//

import Testing
@testable import IssueContract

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

        #expect(changes.isEmpty)
    }

    @Test("area labels the form never named are kept")
    func labelsOutsideTheFormStay() {
        let changes = IssueContract.labelChanges(for: makeSUT(area: "ui", labels: ["area: sample"], priority: "Low"))

        #expect(changes == LabelChanges(add: ["area: ui"], remove: []))
    }

    @Test("the label set is the areas then needs-triage, with unique names")
    func labelSet() {
        let names = IssueContract.labels.map(\.name)

        #expect(names.last == "needs-triage")
        #expect(Set(names).count == names.count)
        #expect(IssueContract.areas.allSatisfy { $0.name.hasPrefix(IssueContract.areaPrefix) })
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
