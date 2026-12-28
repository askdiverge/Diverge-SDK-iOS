//
//  IssueContract.swift
//  IssueContract
//

import Foundation

/// The rules every issue in this repository follows, written down in ``guide``: an issue
/// type, a plain descriptive title, the answered sections of its type's form and at least
/// one area label. Diverge sets the organization's ``priorityField`` at triage. GitHub
/// cannot refuse an issue, so the Issue check workflow reports a broken rule in a comment.
package enum IssueContract {

    /// Where the contract is written down for reporters, relative to the repository root.
    package static let guide = "Docs/ops/issues.md"

    /// The organization's single-select issue field Diverge sets at triage. Its options,
    /// most important first, are Urgent, High, Medium and Low.
    package static let priorityField = "Priority"

    /// The form field whose answer names the areas, such as `ui, networking`.
    package static let areaSection = "Area"

    /// The prefix that turns a form's area answer into its label name.
    package static let areaPrefix = "area: "

    /// Where the work is. The forms' Area dropdown offers each name after ``areaPrefix``.
    package static let areas: [IssueLabel] = [
        area("ui", "The chat screen, theming, localisation and accessibility"),
        area("engine", "Conversation state, wire models and SSE parsing"),
        area("networking", "Requests, the host's token and the streaming transport"),
        area("sample", "The Sample app host developers copy from"),
        area("docs", "README, DocC and the integration guides"),
        area("infrastructure", "CI, releases and repository tooling")
    ]

    /// On every open issue whose ``priorityField`` is empty, until triage sets it.
    package static let needsTriage = IssueLabel(
        name: "needs-triage",
        color: "ededed",
        description: "Waiting for Diverge to set a priority"
    )

    /// Every label the contract uses, in the order the labels command applies them.
    package static var labels: [IssueLabel] {
        self.areas + [self.needsTriage]
    }

    /// The area labels the form's Area answer in `body` names, in the order it names them.
    /// Values that match no area are left out.
    package static func formAreas(in body: String) -> [String] {
        let known = Set(self.areas.map(\.name))
        let answer = FormSections(body: body)[self.areaSection] ?? ""
        return answer
            .split { $0 == "," || $0.isNewline }
            .map { self.areaPrefix + $0.trimmingCharacters(in: .whitespaces).lowercased() }
            .filter { known.contains($0) }
    }

    /// Why an open issue breaks the contract, one sentence per rule, or an empty list when
    /// it follows every rule.
    package static func problems(of issue: IssueSnapshot) -> [String] {
        let kind = issue.type.flatMap(IssueKind.init(rawValue:))
        var problems: [String] = []
        if kind == nil {
            problems.append(
                "This issue has no type yet. Diverge sets it at triage; next time, open the issue from its Bug report, Feature request or Task form, which sets it."
            )
        }
        problems += self.titleProblems(issue.title)
        if let kind {
            problems += self.sectionProblems(kind, body: issue.body)
        }
        let known = Set(self.areas.map(\.name))
        if !issue.labels.contains(where: known.contains) && self.formAreas(in: issue.body).isEmpty {
            let names = self.areas.map(\.name).joined(separator: ", ")
            problems.append("Choose at least one area in the form's Area field, or add a label: \(names).")
        }
        return problems
    }

    /// The labels the check adds to and removes from an open issue: the areas its form
    /// answer names while the issue has no area label, and ``needsTriage`` while its priority
    /// is empty. Once an issue has an area label, triage owns the areas.
    package static func labelChanges(for issue: IssueSnapshot) -> LabelChanges {
        let current = Set(issue.labels)
        let known = Set(self.areas.map(\.name))
        var add: [String] = []
        if !current.contains(where: known.contains) {
            for name in self.formAreas(in: issue.body) where !add.contains(name) {
                add.append(name)
            }
        }
        var remove: [String] = []
        switch (issue.priority, current.contains(self.needsTriage.name)) {
        case (nil, false): add.append(self.needsTriage.name)
        case (.some, true): remove.append(self.needsTriage.name)
        case (nil, true), (.some, false): break
        }
        return LabelChanges(add: add, remove: remove)
    }
}

// MARK: - Rules

private extension IssueContract {

    static func area(_ name: String, _ description: String) -> IssueLabel {
        IssueLabel(name: self.areaPrefix + name, color: "1d76db", description: description)
    }

    static func titleProblems(_ title: String) -> [String] {
        let text = title.trimmingCharacters(in: .whitespacesAndNewlines)
        var problems: [String] = []
        if !(10...100).contains(text.count) {
            problems.append("Write a title of 10 to 100 characters that says what is wrong or needed.")
        }
        if self.startsLowercase(text) {
            problems.append("Start the title with a capital letter.")
        }
        if self.isTagged(text) {
            problems.append(
                "Keep the title a plain description: the type, area and priority are set on the issue, not written in the title."
            )
        }
        return problems
    }

    /// Whether the title starts with a lowercase letter and its first word has no capital.
    /// Product names and code such as `iOS`, `iPhone` or `setMetadata` carry a capital later
    /// in the word, and scripts without letter case have none to ask for.
    static func startsLowercase(_ text: String) -> Bool {
        let word = text.prefix { !$0.isWhitespace && $0 != ":" }
        guard word.first?.isLowercase == true else { return false }
        return !word.contains(where: \.isUppercase)
    }

    /// Whether the title carries a tag that belongs in the type, labels or priority: a
    /// leading `[Bug]`, a parenthesised `(high prio)`, a shouted `URGENT` or `ASAP`, or an
    /// `Urgent:` prefix. Code such as `[String: Any]` or `setMetadata(priority:)` is not a tag.
    static func isTagged(_ text: String) -> Bool {
        let leadingTag = /^\[[\w \/-]+\]/
        let priorityNote = /(?:^|\s)\([^)]*\bprio(?:rity)?\b[^)]*\)/.ignoresCase()
        let shouted = /\b(?:URGENT|ASAP)\b/
        let prefix = /^(?:urgent|asap)\s*[:!–-]/.ignoresCase()
        return text.firstMatch(of: leadingTag) != nil
            || text.firstMatch(of: priorityNote) != nil
            || text.firstMatch(of: shouted) != nil
            || text.firstMatch(of: prefix) != nil
    }

    static func sectionProblems(_ kind: IssueKind, body: String) -> [String] {
        let sections = FormSections(body: body)
        return kind.requiredSections
            .filter { $0 != self.areaSection && !sections.isAnswered($0) }
            .map { "Fill in the \"### \($0)\" section of the \(kind.rawValue) form." }
    }
}
