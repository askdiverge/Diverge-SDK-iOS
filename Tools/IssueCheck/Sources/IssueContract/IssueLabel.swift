//
//  IssueLabel.swift
//  IssueContract
//

/// A repository label the issue contract uses, as GitHub's labels API reads and writes it.
package struct IssueLabel: Encodable, Sendable, Equatable {

    /// The label's name, such as `area: ui`.
    package let name: String
    /// The colour as six hex digits without `#`, the form the labels API takes.
    package let color: String
    /// The text GitHub shows when someone hovers over the label.
    package let description: String

    /// Creates a label; `color` is six hex digits without `#`.
    package init(name: String, color: String, description: String) {
        self.name = name
        self.color = color
        self.description = description
    }
}
