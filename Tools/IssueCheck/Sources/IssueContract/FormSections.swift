//
//  FormSections.swift
//  IssueContract
//

import Foundation

/// The answers in an issue body written by an issue form: each field becomes a
/// `### <label>` heading followed by its answer. Headings match case-insensitively, and the
/// first of two equal headings wins.
package struct FormSections: Sendable {

    /// The text GitHub writes under a heading whose optional field was left empty.
    package static let noResponse = "_No response_"

    private let answers: [String: String]

    /// Reads every `##` or deeper heading in `body` and the trimmed text up to the next one.
    package init(body: String) {
        var answers: [String: String] = [:]
        var heading: String?
        var lines: [Substring] = []
        for line in body.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            guard let title = Self.heading(in: line) else {
                lines.append(line)
                continue
            }
            if let heading, answers[heading] == nil {
                answers[heading] = Self.trimmed(lines)
            }
            heading = title.lowercased()
            lines = []
        }
        if let heading, answers[heading] == nil {
            answers[heading] = Self.trimmed(lines)
        }
        self.answers = answers
    }

    /// The answer under `heading`, or `nil` when the body has no such heading.
    package subscript(heading: String) -> String? {
        self.answers[heading.lowercased()]
    }

    /// Whether `heading` is present with an answer other than blank or ``noResponse``.
    package func isAnswered(_ heading: String) -> Bool {
        guard let answer = self[heading] else { return false }
        return !answer.isEmpty && answer != Self.noResponse
    }
}

// MARK: - Parsing

private extension FormSections {

    /// The title of a Markdown heading of level two or deeper, or `nil` for any other line.
    static func heading(in line: Substring) -> String? {
        let hashes = line.prefix { $0 == "#" }
        let rest = line.dropFirst(hashes.count)
        guard hashes.count >= 2, rest.first == " " || rest.first == "\t" else { return nil }
        return rest.trimmingCharacters(in: .whitespaces)
    }

    static func trimmed(_ lines: [Substring]) -> String {
        lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
