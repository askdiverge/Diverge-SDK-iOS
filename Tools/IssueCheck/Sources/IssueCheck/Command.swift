//
//  Command.swift
//  IssueCheck
//

/// What the command line asks for. Both commands print their changes and make them only
/// with `--apply`.
enum Command: Equatable {
    /// Check one issue, or the `needs-triage` queue when `issue` is `nil`.
    case check(issue: Int?, apply: Bool)
    /// Report the label changes the contract needs, and make them when `apply` is set.
    case labels(apply: Bool)

    /// The usage line printed with a ``UsageError``.
    static let usage = "issue-check check [<number>] [--apply] | issue-check labels [--apply]"

    /// Parses the arguments after the executable name. `check` without a number reads
    /// `ISSUE_NUMBER` from `environment`, and checks the queue when that is unset or empty.
    init(arguments: [String], environment: [String: String]) throws(UsageError) {
        let flags = Set(arguments.dropFirst().filter { $0.hasPrefix("--") })
        let values = arguments.dropFirst().filter { !$0.hasPrefix("--") }
        let apply = flags.contains("--apply")
        guard flags.isSubset(of: ["--apply"]) else { throw UsageError(arguments: arguments) }
        switch arguments.first {
        case "check" where values.count <= 1:
            let number = values.first ?? environment["ISSUE_NUMBER"].flatMap { $0.isEmpty ? nil : $0 }
            guard let number else {
                self = .check(issue: nil, apply: apply)
                return
            }
            guard let issue = Int(number), issue > 0 else { throw UsageError(arguments: arguments) }
            self = .check(issue: issue, apply: apply)
        case "labels" where values.isEmpty:
            self = .labels(apply: apply)
        default:
            throw UsageError(arguments: arguments)
        }
    }
}
