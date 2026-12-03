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

    /// Every field of this type's form, in the form's order, by the heading GitHub writes
    /// into the body (`### SDK version`).
    package var sections: [String] {
        switch self {
        case .bug:
            [
                "What happened",
                "What should have happened",
                "How to reproduce it",
                "SDK version",
                "iOS version and device",
                "Xcode version",
                "Environment",
                "Impact",
                IssueContract.areaSection
            ]
        case .feature:
            ["The need", "Suggested solution", "Requested by", "Urgency", IssueContract.areaSection]
        case .task:
            ["The work", IssueContract.areaSection]
        }
    }

    /// The sections an issue of this type answers. The forms mark the same fields `required`.
    package var requiredSections: [String] {
        self.sections.filter { !self.optionalSections.contains($0) }
    }

    /// The headings of every form, lowercased. ``FormSections`` splits a body at these and
    /// reads any other heading as part of an answer.
    package static let allSections = Set(Self.allCases.flatMap(\.sections).map { $0.lowercased() })
}

// MARK: - Optional fields

private extension IssueKind {

    var optionalSections: Set<String> {
        switch self {
        case .bug: ["How to reproduce it", "Xcode version", "Environment"]
        case .feature: ["Suggested solution", "Requested by"]
        case .task: []
        }
    }
}
