//
//  IssueCheck.swift
//  IssueCheck
//

import Foundation

/// Applies the issue contract to the repository's GitHub issues.
///
///     issue-check check [<number>] [--dry-run]
///     issue-check labels [--apply]
///
/// `check` checks one issue, given as an argument or `ISSUE_NUMBER`, or without one every
/// open issue labeled `needs-triage`. `labels` creates or updates the contract's labels.
/// `GITHUB_REPOSITORY` names the repository; it defaults to ``defaultRepository``.
@main
enum IssueCheck {

    /// The repository the command acts on outside GitHub Actions.
    static let defaultRepository = "askdiverge/Diverge-SDK-iOS"

    static func main() {
        let environment = ProcessInfo.processInfo.environment
        let github = GitHubCLI(repository: environment["GITHUB_REPOSITORY"] ?? Self.defaultRepository)
        do {
            switch try Command(arguments: Array(CommandLine.arguments.dropFirst()), environment: environment) {
            case let .check(issue, dryRun):
                try Self.check(issue: issue, dryRun: dryRun, github: github)
            case let .labels(apply):
                try Self.syncLabels(apply: apply, github: github)
            }
        } catch {
            FileHandle.standardError.write(Data("issue-check: \(error)\n".utf8))
            exit(1)
        }
    }
}

/// What the command line asks for.
enum Command: Equatable {
    /// Check one issue, or the `needs-triage` queue when `issue` is `nil`.
    case check(issue: Int?, dryRun: Bool)
    /// Report the label changes the contract needs, and make them when `apply` is set.
    case labels(apply: Bool)

    init(arguments: [String], environment: [String: String]) throws(UsageError) {
        let flags = Set(arguments.dropFirst().filter { $0.hasPrefix("--") })
        let values = arguments.dropFirst().filter { !$0.hasPrefix("--") }
        switch arguments.first {
        case "check" where flags.isSubset(of: ["--dry-run"]) && values.count <= 1:
            let number = values.first ?? environment["ISSUE_NUMBER"].flatMap { $0.isEmpty ? nil : $0 }
            guard let number else {
                self = .check(issue: nil, dryRun: flags.contains("--dry-run"))
                return
            }
            guard let issue = Int(number), issue > 0 else { throw UsageError(arguments: arguments) }
            self = .check(issue: issue, dryRun: flags.contains("--dry-run"))
        case "labels" where flags.isSubset(of: ["--apply"]) && values.isEmpty:
            self = .labels(apply: flags.contains("--apply"))
        default:
            throw UsageError(arguments: arguments)
        }
    }
}

/// The command line matched neither command.
struct UsageError: Error, CustomStringConvertible {
    let arguments: [String]

    var description: String {
        "unexpected arguments \(self.arguments); usage: issue-check check [<number>] [--dry-run] | issue-check labels [--apply]"
    }
}
