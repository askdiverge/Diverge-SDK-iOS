//
//  GitHubCLI.swift
//  IssueCheck
//

import Foundation

/// Reaches GitHub through `gh api`, which supplies the token: `GH_TOKEN` in the workflow,
/// the developer's `gh auth` session locally. Arguments go to `gh` as an array and request
/// bodies through standard input, so issue text never passes through a shell. Stateless
/// and `Sendable`.
struct GitHubCLI: GitHubTransport {

    func request(method: String, path: String, paginated: Bool, body: Data?) throws(GitHubError) -> Data {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/env")
        process.arguments = ["gh", "api"] + Self.headers + ["--method", method]
            + (paginated ? ["--paginate", "--slurp"] : [])
            + [path]
            + (body == nil ? [] : ["--input", "-"])
        let output = Pipe()
        let input = Pipe()
        process.standardOutput = output
        process.standardInput = body == nil ? FileHandle.nullDevice : input
        do {
            try process.run()
            if let body {
                try input.fileHandleForWriting.write(contentsOf: body)
                try input.fileHandleForWriting.close()
            }
        } catch {
            throw .launch(reason: String(describing: error))
        }
        let data = output.fileHandleForReading.readDataToEndOfFile()
        process.waitUntilExit()
        guard process.terminationStatus == 0 else {
            throw .request(path: path, status: process.terminationStatus)
        }
        return data
    }
}

// MARK: - Arguments

private extension GitHubCLI {

    static let headers = [
        "-H", "Accept: application/vnd.github+json",
        "-H", "X-GitHub-Api-Version: 2022-11-28"
    ]
}
