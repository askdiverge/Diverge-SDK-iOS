//
//  IssueKind.swift
//  IssueContract
//

/// The organization's issue types, which the issue forms set. Every issue has one; the
/// type replaces `bug` and `enhancement` labels.
package enum IssueKind: String, CaseIterable, Sendable {
    case bug = "Bug"
    case feature = "Feature"
    case task = "Task"

    /// The form sections an issue of this type answers, by the headings GitHub writes into
    /// the body (`### SDK version`). The forms mark the same fields `required`.
    package var requiredSections: [String] {
        switch self {
        case .bug:
            [
                "What happened",
                "What should have happened",
                "SDK version",
                "iOS version and device",
                "Impact",
                IssueContract.areaSection
            ]
        case .feature:
            ["The need", "Urgency", IssueContract.areaSection]
        case .task:
            ["The work", IssueContract.areaSection]
        }
    }
}
