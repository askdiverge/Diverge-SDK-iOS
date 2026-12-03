//
//  IssueJSON.swift
//  IssueCheckTests
//

import Foundation

/// Builds REST JSON literals shaped like GitHub's issue and comment responses.
enum IssueJSON {

    /// A bug body as the bug form writes it, naming `area` in its Area section.
    static func bugBody(area: String = "ui") -> String {
        """
        ### What happened

        The chat opens blank.

        ### What should have happened

        The greeting shows.

        ### SDK version

        1.1.1

        ### iOS version and device

        iOS 26.1 on iPhone 16

        ### Impact

        A workaround exists

        ### Area

        \(area)
        """
    }

    /// One issue. `priority` fills the Priority field, and `isPullRequest` adds the
    /// `pull_request` object the issues API puts on pull requests.
    static func issue(
        number: Int,
        title: String = "Chat opens blank on first launch",
        body: String = IssueJSON.bugBody(),
        type: String? = "Bug",
        labels: [String] = [],
        priority: String? = nil,
        state: String = "open",
        isPullRequest: Bool = false
    ) -> String {
        var object: [String: Any] = [
            "number": number,
            "title": title,
            "body": body,
            "state": state,
            "labels": labels.map { ["name": $0, "color": "1d76db", "description": NSNull()] as [String: Any] },
            "type": type.map { ["name": $0] as Any } ?? NSNull(),
            "issue_field_values": priority.map {
                [["issue_field_name": "Priority", "single_select_option": ["name": $0]] as [String: Any]]
            } ?? []
        ]
        if isPullRequest {
            object["pull_request"] = ["url": "https://api.github.com/repos/askdiverge/Diverge-SDK-iOS/pulls/\(number)"]
        }
        return Self.string(object)
    }

    /// One comment written by an account of `authorType` (`Bot` or `User`).
    static func comment(id: Int, body: String, authorType: String = "Bot") -> String {
        Self.string(["id": id, "body": body, "user": ["type": authorType]])
    }

    /// A JSON array of already-encoded elements.
    static func array(_ elements: [String]) -> String {
        "[\(elements.joined(separator: ","))]"
    }

    private static func string(_ object: [String: Any]) -> String {
        // JSONSerialization cannot fail for a dictionary of strings, numbers, arrays and nulls.
        let data = (try? JSONSerialization.data(withJSONObject: object, options: [.sortedKeys])) ?? Data()
        return String(decoding: data, as: UTF8.self)
    }
}
