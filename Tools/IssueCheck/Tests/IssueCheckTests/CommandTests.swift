//
//  CommandTests.swift
//  IssueCheckTests
//

import Testing
@testable import IssueCheck

@Suite("Command — parsing the command line")
struct CommandTests {

    @Test("check and labels print by default and write only with --apply", arguments: [
        (["check", "12"], Command.check(issue: 12, apply: false)),
        (["check", "--apply", "12"], Command.check(issue: 12, apply: true)),
        (["check"], Command.check(issue: nil, apply: false)),
        (["labels"], Command.labels(apply: false)),
        (["labels", "--apply"], Command.labels(apply: true))
    ])
    func parsesCommands(arguments: [String], expected: Command) throws {
        let command = try makeSUT(arguments)

        #expect(command == expected)
    }

    @Test("check reads ISSUE_NUMBER when no number is given, and sweeps when it is empty")
    func readsIssueNumberFromEnvironment() throws {
        let fromEnvironment = try makeSUT(["check", "--apply"], environment: ["ISSUE_NUMBER": "7"])
        let emptyEnvironment = try makeSUT(["check", "--apply"], environment: ["ISSUE_NUMBER": ""])
        let argumentWins = try makeSUT(["check", "3"], environment: ["ISSUE_NUMBER": "7"])

        #expect(fromEnvironment == .check(issue: 7, apply: true))
        #expect(emptyEnvironment == .check(issue: nil, apply: true))
        #expect(argumentWins == .check(issue: 3, apply: false))
    }

    @Test("unknown commands, flags and numbers are usage errors", arguments: [
        [],
        ["sweep"],
        ["check", "abc"],
        ["check", "0"],
        ["check", "1", "2"],
        ["check", "--dry-run"],
        ["labels", "--force"],
        ["labels", "extra"]
    ])
    func rejectsUnknownInput(arguments: [String]) {
        #expect(throws: UsageError(arguments: arguments)) {
            try makeSUT(arguments)
        }
    }

    private func makeSUT(_ arguments: [String], environment: [String: String] = [:]) throws(UsageError) -> Command {
        try Command(arguments: arguments, environment: environment)
    }
}
