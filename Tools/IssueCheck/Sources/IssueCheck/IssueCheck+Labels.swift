//
//  IssueCheck+Labels.swift
//  IssueCheck
//

import IssueContract

extension IssueCheck {

    /// Prints each contract label that is missing from the repository or differs in colour
    /// or description, and creates or updates it when `apply` is set. Labels outside the
    /// contract are kept.
    static func syncLabels(apply: Bool, github: GitHubClient) throws(GitHubError) {
        let existing = try github.getAll("labels?per_page=100", as: GitHubLabel.self)
        for label in IssueContract.labels {
            let current = existing.first { $0.name == label.name }
            if let current, current.color == label.color, current.description == label.description {
                continue
            }
            print("\(current == nil ? "create" : "update") \(label.name)")
            guard apply else { continue }
            if current == nil {
                try github.send("POST", "labels", body: label)
            } else {
                try github.send(
                    "PATCH",
                    "labels/\(GitHubClient.pathSegment(label.name))",
                    body: LabelUpdate(color: label.color, description: label.description)
                )
            }
        }
        if !apply {
            print("Dry run; pass --apply to change the labels.")
        }
    }
}

/// The body of `PATCH labels/<name>`.
private struct LabelUpdate: Encodable {
    let color: String
    let description: String
}
