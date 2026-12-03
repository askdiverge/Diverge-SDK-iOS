//
//  UsageError.swift
//  IssueCheck
//

/// The command line matched neither command, or named an issue that is not a positive
/// number (as an argument or in `ISSUE_NUMBER`).
struct UsageError: Error, Equatable, CustomStringConvertible {
    let arguments: [String]

    var description: String {
        "unexpected arguments \(self.arguments) or ISSUE_NUMBER; usage: \(Command.usage)"
    }
}
