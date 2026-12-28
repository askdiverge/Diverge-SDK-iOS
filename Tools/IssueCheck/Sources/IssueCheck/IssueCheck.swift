//
//  IssueCheck.swift
//  IssueCheck
//

import Foundation

/// Applies the issue contract to the repository's GitHub issues; ``Command`` lists the
/// commands. `GITHUB_REPOSITORY` names the repository and defaults to ``defaultRepository``.
@main
enum IssueCheck {

    /// The repository the command acts on outside GitHub Actions.
    static let defaultRepository = "askdiverge/Diverge-SDK-iOS"

    static func main() {
        // A request body is written to `gh` through a pipe. If `gh` exits first, the write
        // fails with an error the tool reports, instead of SIGPIPE ending it silently.
        signal(SIGPIPE, SIG_IGN)
        let environment = ProcessInfo.processInfo.environment
        let repository = environment["GITHUB_REPOSITORY"].flatMap { $0.isEmpty ? nil : $0 }
        let github = GitHubClient(repository: repository ?? Self.defaultRepository, transport: GitHubCLI())
        do {
            switch try Command(arguments: Array(CommandLine.arguments.dropFirst()), environment: environment) {
            case let .check(issue, apply):
                try Self.check(issue: issue, apply: apply, github: github)
            case let .labels(apply):
                try Self.syncLabels(apply: apply, github: github)
            }
        } catch {
            Self.printError("\(error)")
            exit(1)
        }
    }

    /// Writes `message` to standard error, prefixed with the tool's name.
    static func printError(_ message: String) {
        FileHandle.standardError.write(Data("issue-check: \(message)\n".utf8))
    }
}
