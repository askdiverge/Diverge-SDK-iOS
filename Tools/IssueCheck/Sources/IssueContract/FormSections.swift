//
//  FormSections.swift
//  IssueContract
//

import Foundation

/// The answers in an issue body written by an issue form: each field becomes a
/// `### <label>` heading followed by its answer.
///
/// Only the forms' own labels (``IssueKind/allSections``) start a section, matched
/// case-insensitively and outside code fences, so a heading the reporter writes inside an
/// answer stays part of that answer. When a label appears twice the last one wins: a form
/// writes its fields in order, so a copy pasted into an earlier answer comes first.
package struct FormSections: Sendable {

    /// The text GitHub writes under a heading whose optional field was left empty.
    package static let noResponse = "_No response_"

    private let answers: [String: String]

    /// Reads the answer under each form label in `body`, trimmed.
    package init(body: String) {
        var answers: [String: String] = [:]
        var section: String?
        var lines: [Substring] = []
        var inFence = false
        for line in body.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline) {
            if Self.isFence(line) {
                inFence.toggle()
            }
            guard !inFence, let label = Self.formLabel(in: line) else {
                lines.append(line)
                continue
            }
            if let section {
                answers[section] = Self.trimmed(lines)
            }
            section = label
            lines = []
        }
        if let section {
            answers[section] = Self.trimmed(lines)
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

    /// The lowercased form label of a Markdown heading of level two or deeper, or `nil` for
    /// any other line, including a heading that is not a form label.
    static func formLabel(in line: Substring) -> String? {
        let hashes = line.prefix { $0 == "#" }
        let rest = line.dropFirst(hashes.count)
        guard hashes.count >= 2, rest.first == " " || rest.first == "\t" else { return nil }
        let label = rest.trimmingCharacters(in: .whitespaces).lowercased()
        return IssueKind.allSections.contains(label) ? label : nil
    }

    /// Whether `line` opens or closes a fenced code block.
    static func isFence(_ line: Substring) -> Bool {
        let text = line.drop { $0 == " " }
        return text.hasPrefix("```") || text.hasPrefix("~~~")
    }

    static func trimmed(_ lines: [Substring]) -> String {
        lines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
