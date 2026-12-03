//
//  GitHubLabel.swift
//  IssueCheck
//

/// A label as the labels and issues APIs return it.
struct GitHubLabel: Decodable, Sendable {
    let name: String
    let color: String
    let description: String?
}
