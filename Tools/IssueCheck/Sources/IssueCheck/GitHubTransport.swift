//
//  GitHubTransport.swift
//  IssueCheck
//

import Foundation

/// Sends one REST request to GitHub. ``GitHubCLI`` is the real one; tests record requests
/// and answer from JSON literals.
protocol GitHubTransport: Sendable {

    /// Sends `method` to `path`, such as `repos/owner/name/issues/12`, with `body` as the
    /// JSON request body, and returns the response body. When `paginated`, it follows every
    /// page of a list endpoint and returns a JSON array with one element per page.
    func request(method: String, path: String, paginated: Bool, body: Data?) throws(GitHubError) -> Data
}
