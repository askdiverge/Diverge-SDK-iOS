//
//  IssueCheck+Check.swift
//  IssueCheck
//

import IssueContract

extension IssueCheck {

    /// Starts the check's own comment, so a later run finds and replaces it.
    static let commentMarker = "<!-- issue-contract -->"

    /// Checks `issue`, or every open `needs-triage` issue when it is `nil`: adds the areas
    /// the form names while the issue has none, adds `needs-triage` while the priority is
    /// empty and removes it once set, and keeps one comment listing what the issue is
    /// missing. Without `apply` it prints the changes and makes none.
    ///
    /// A sweep checks every issue in the queue even when some fail, and then throws
    /// ``GitHubError/sweep(failed:)``.
    static func check(issue: Int?, apply: Bool, github: GitHubClient) throws(GitHubError) {
        if let issue {
            try Self.checkIssue(issue, apply: apply, github: github)
            return
        }
        var failed = 0
        for number in try Self.triageQueue(github) {
            do {
                try Self.checkIssue(number, apply: apply, github: github)
            } catch {
                Self.printError("#\(number): \(error)")
                failed += 1
            }
        }
        if failed > 0 {
            throw .sweep(failed: failed)
        }
    }

    /// The check's comment listing `problems`, linking the guide on the default branch.
    static func commentBody(_ problems: [String], repository: String) -> String {
        let guide = "https://github.com/\(repository)/blob/main/\(IssueContract.guide)"
        return ([
            Self.commentMarker,
            "This issue does not follow the [issue format](\(guide)) yet:",
            ""
        ] + problems.map { "- \($0)" } + [
            "",
            "Editing the issue checks it again, and this comment goes away once nothing is missing."
        ]).joined(separator: "\n")
    }
}

// MARK: - One issue

private extension IssueCheck {

    static func checkIssue(_ number: Int, apply: Bool, github: GitHubClient) throws(GitHubError) {
        let issue = try github.get("issues/\(number)", as: GitHubIssue.self)
        guard issue.isOpenIssue else {
            print("#\(number): not an open issue, skipped")
            return
        }

        let snapshot = issue.snapshot
        let changes = IssueContract.labelChanges(for: snapshot)
        let labels = snapshot.labels.filter { !changes.remove.contains($0) } + changes.add
        let problems = IssueContract.problems(of: IssueSnapshot(
            title: snapshot.title,
            body: snapshot.body,
            type: snapshot.type,
            labels: labels,
            priority: snapshot.priority
        ))

        guard apply else {
            print("#\(number): add \(changes.add), remove \(changes.remove)")
            problems.forEach { print("#\(number): \($0)") }
            return
        }
        try Self.apply(changes, to: number, github: github)
        try Self.updateComment(on: number, problems: problems, github: github)
    }

    static func apply(_ changes: LabelChanges, to number: Int, github: GitHubClient) throws(GitHubError) {
        if !changes.add.isEmpty {
            try github.send("POST", "issues/\(number)/labels", body: LabelNames(labels: changes.add))
        }
        for name in changes.remove {
            try github.send("DELETE", "issues/\(number)/labels/\(GitHubClient.pathSegment(name))")
        }
    }

    /// Writes, replaces or deletes the check's comment so it lists exactly `problems`.
    static func updateComment(on number: Int, problems: [String], github: GitHubClient) throws(GitHubError) {
        let existing = try github.getAll("issues/\(number)/comments?per_page=100", as: GitHubComment.self)
            .first { $0.user?.type == "Bot" && $0.body?.hasPrefix(Self.commentMarker) == true }

        guard !problems.isEmpty else {
            if let existing {
                try github.send("DELETE", "issues/comments/\(existing.id)")
            }
            return
        }
        let body = Self.commentBody(problems, repository: github.repository)
        if let existing {
            guard existing.body != body else { return }
            try github.send("PATCH", "issues/comments/\(existing.id)", body: CommentBody(body: body))
        } else {
            try github.send("POST", "issues/\(number)/comments", body: CommentBody(body: body))
        }
        print("#\(number): reported \(problems.count) \(problems.count == 1 ? "problem" : "problems")")
    }

    /// The open issues waiting for a priority. Setting an issue field sends no issue event,
    /// so the scheduled run reads this queue to take `needs-triage` off triaged issues.
    static func triageQueue(_ github: GitHubClient) throws(GitHubError) -> [Int] {
        let label = GitHubClient.pathSegment(IssueContract.needsTriage.name)
        return try github.getAll("issues?state=open&labels=\(label)&per_page=100", as: GitHubIssue.self)
            .filter(\.isOpenIssue)
            .map(\.number)
    }
}

// MARK: - Request bodies

/// The body of `POST issues/<number>/labels`.
private struct LabelNames: Encodable {
    let labels: [String]
}

/// The body of a comment create or update.
private struct CommentBody: Encodable {
    let body: String
}
