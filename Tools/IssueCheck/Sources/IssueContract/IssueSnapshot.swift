//
//  IssueSnapshot.swift
//  IssueContract
//

/// The parts of an open issue the contract reads, as the issues API returns them when the
/// check runs.
package struct IssueSnapshot: Sendable, Equatable {

    /// The issue's title as written.
    package let title: String
    /// The Markdown body; an issue opened without one reads as empty.
    package let body: String
    /// The name of the issue type, such as `Bug`, or `nil` when none is set.
    package let type: String?
    /// The names of the labels on the issue.
    package let labels: [String]
    /// The option set in ``IssueContract/priorityField``, such as `High`, or `nil` before triage.
    package let priority: String?

    /// Creates a snapshot from the issue's fields as GitHub returns them.
    package init(title: String, body: String, type: String?, labels: [String], priority: String?) {
        self.title = title
        self.body = body
        self.type = type
        self.labels = labels
        self.priority = priority
    }
}
