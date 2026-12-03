//
//  GitHubIssue.swift
//  IssueCheck
//

import IssueContract

/// The fields of a REST issue the check reads. The issues API also lists pull requests,
/// which carry ``pullRequest``.
struct GitHubIssue: Decodable, Sendable {

    /// The issue type GitHub returns as an object.
    struct IssueType: Decodable, Sendable {
        let name: String
    }

    /// One organization issue field and the value set on this issue.
    struct FieldValue: Decodable, Sendable {

        /// The chosen option of a single-select field.
        struct Option: Decodable, Sendable {
            let name: String
        }

        let issueFieldName: String
        let singleSelectOption: Option?
    }

    /// Present only on pull requests; its contents are not read.
    struct PullRequestLink: Decodable, Sendable {}

    let number: Int
    let title: String
    let body: String?
    let state: String
    let labels: [GitHubLabel]
    let type: IssueType?
    let issueFieldValues: [FieldValue]?
    let pullRequest: PullRequestLink?

    /// Whether the check applies: an open issue, not a pull request.
    var isOpenIssue: Bool {
        self.state == "open" && self.pullRequest == nil
    }

    /// The issue as the contract reads it.
    var snapshot: IssueSnapshot {
        let priority = self.issueFieldValues?
            .first { $0.issueFieldName == IssueContract.priorityField }?
            .singleSelectOption?
            .name
        return IssueSnapshot(
            title: self.title,
            body: self.body ?? "",
            type: self.type?.name,
            labels: self.labels.map(\.name),
            priority: priority
        )
    }
}

/// A label as the labels and issues APIs return it.
struct GitHubLabel: Decodable, Sendable {
    let name: String
    let color: String
    let description: String?
}

/// An issue comment and the kind of account that wrote it.
struct GitHubComment: Decodable, Sendable {

    /// The comment's author; `type` is `Bot` for the workflow's token.
    struct Author: Decodable, Sendable {
        let type: String
    }

    let id: Int
    let body: String?
    let user: Author?
}
