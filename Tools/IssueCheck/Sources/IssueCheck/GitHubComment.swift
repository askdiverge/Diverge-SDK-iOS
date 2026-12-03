//
//  GitHubComment.swift
//  IssueCheck
//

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
