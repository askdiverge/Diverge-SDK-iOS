//
//  LabelChanges.swift
//  IssueContract
//

/// The label names the check adds to and removes from one issue.
package struct LabelChanges: Sendable, Equatable {

    /// Names to add, in the order the form answer names them, then ``IssueContract/needsTriage``.
    package let add: [String]
    /// Names to remove.
    package let remove: [String]

    /// Creates the changes from label names to add and to remove.
    package init(add: [String], remove: [String]) {
        self.add = add
        self.remove = remove
    }
}
