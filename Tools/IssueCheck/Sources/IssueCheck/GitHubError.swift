//
//  GitHubError.swift
//  IssueCheck
//

/// Why a call to GitHub failed. `gh` prints the API's own message to standard error.
enum GitHubError: Error, Equatable, CustomStringConvertible {
    case launch(reason: String)
    case request(path: String, status: Int32)
    case encoding(path: String, reason: String)
    case decoding(path: String, reason: String)
    /// A sweep checked the rest of the queue after `failed` issues could not be checked.
    case sweep(failed: Int)

    var description: String {
        switch self {
        case let .launch(reason): "could not run gh: \(reason)"
        case let .request(path, status): "gh api \(path) exited with status \(status)"
        case let .encoding(path, reason): "could not encode the body for \(path): \(reason)"
        case let .decoding(path, reason): "could not decode \(path): \(reason)"
        case let .sweep(failed): "\(failed) \(failed == 1 ? "issue" : "issues") could not be checked"
        }
    }
}
