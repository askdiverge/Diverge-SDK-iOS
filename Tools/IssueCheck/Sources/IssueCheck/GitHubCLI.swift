//
//  GitHubCLI.swift
//  IssueCheck
//

import Foundation

/// Calls the GitHub REST API through `gh api`, which supplies the token: `GH_TOKEN` in the
/// workflow, the developer's `gh auth` session locally. Arguments go to `gh` as an array and
/// request bodies through standard input, so issue text never passes through a shell.
/// Stateless and `Sendable`.
struct GitHubCLI: Sendable {

    /// The `owner/name` of the repository every path is relative to.
    let repository: String

    /// Decodes the response to `GET repos/<repository>/<path>`.
    func get<Value: Decodable>(_ path: String, as type: Value.Type = Value.self) throws(GitHubError) -> Value {
        let data = try self.run(["--method", "GET", self.url(path)], input: nil)
        return try Self.decode(Value.self, from: data, path: path)
    }

    /// Decodes every page of a list endpoint, such as `issues/12/comments?per_page=100`.
    func getAll<Element: Decodable>(_ path: String, as type: Element.Type) throws(GitHubError) -> [Element] {
        let data = try self.run(["--method", "GET", "--paginate", "--slurp", self.url(path)], input: nil)
        return try Self.decode([[Element]].self, from: data, path: path).flatMap(\.self)
    }

    /// Sends `method` to `repos/<repository>/<path>` with `body` as JSON, ignoring the response.
    func send(_ method: String, _ path: String, body: some Encodable) throws(GitHubError) {
        let input: Data
        do {
            input = try JSONEncoder().encode(body)
        } catch {
            throw .encoding(path: path, reason: String(describing: error))
        }
        _ = try self.run(["--method", method, self.url(path), "--input", "-"], input: input)
    }

    /// Sends a bodiless `method`, such as `DELETE`, to `repos/<repository>/<path>`.
    func send(_ method: String, _ path: String) throws(GitHubError) {
        _ = try self.run(["--method", method, self.url(path)], input: nil)
    }

    /// `value` as one percent-encoded path segment, such as a label name with a colon and space.
    static func pathSegment(_ value: String) -> String {
        let unreserved = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        return value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? value
    }
}

/// Why a call to GitHub failed. `gh` prints the API's own message to standard error.
enum GitHubError: Error, CustomStringConvertible {
    case launch(reason: String)
    case request(path: String, status: Int32)
    case encoding(path: String, reason: String)
    case decoding(path: String, reason: String)

    var description: String {
        switch self {
        case let .launch(reason): "could not run gh: \(reason)"
        case let .request(path, status): "gh api \(path) exited with status \(status)"
        case let .encoding(path, reason): "could not encode the body for \(path): \(reason)"
        case let .decoding(path, reason): "could not decode \(path): \(reason)"
        }
    }
}

// MARK: - Process

private extension GitHubCLI {

    static let headers = [
        "-H", "Accept: application/vnd.github+json",
        "-H", "X-GitHub-Api-Version: 2022-11-28"
    ]

    func url(_ path: String) -> String {
        "repos/\(self.repository)/\(path)"
    }

    func run(_ arguments: [String], input: Data?) throws(GitHubError) -> Data {
        let path = arguments.first { $0.hasPrefix("repos/") } ?? "gh api"
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/env")
        process.arguments = ["gh", "api"] + Self.headers + arguments
        let output = Pipe()
        let request = Pipe()
        process.standardOutput = output
        process.standardInput = input == nil ? FileHandle.nullDevice : request
        do {
            try process.run()
            if let input {
                try request.fileHandleForWriting.write(contentsOf: input)
                try request.fileHandleForWriting.close()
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

    static func decode<Value: Decodable>(_ type: Value.Type, from data: Data, path: String) throws(GitHubError) -> Value {
        let decoder = JSONDecoder()
        decoder.keyDecodingStrategy = .convertFromSnakeCase
        do {
            return try decoder.decode(type, from: data)
        } catch {
            throw .decoding(path: path, reason: String(describing: error))
        }
    }
}
