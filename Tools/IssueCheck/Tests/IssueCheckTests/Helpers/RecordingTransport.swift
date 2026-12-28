//
//  RecordingTransport.swift
//  IssueCheckTests
//

import Foundation
import Synchronization
import Testing
@testable import IssueCheck

/// Stands in for GitHub: records every request and answers `GET`s from JSON literals keyed
/// by path. No process is started and nothing leaves the test. A `GET` with no literal and
/// any path in `failing` fail the way `gh` does for an API error.
final class RecordingTransport: GitHubTransport {

    /// One request as ``GitHubClient`` sent it.
    struct Request: Equatable {
        let method: String
        let path: String
        let body: Data?

        /// The JSON request body decoded as `type`.
        func decoded<Value: Decodable>(_ type: Value.Type) throws -> Value {
            try JSONDecoder().decode(type, from: try #require(self.body))
        }
    }

    private let responses: [String: String]
    private let failing: Set<String>
    private let recorded = Mutex<[Request]>([])

    /// - Parameters:
    ///   - responses: The JSON each `GET` path returns; for a list endpoint, one page.
    ///   - failing: Paths whose requests fail, whatever the method.
    init(responses: [String: String], failing: Set<String> = []) {
        self.responses = responses
        self.failing = failing
    }

    /// Every request, in order.
    var requests: [Request] {
        self.recorded.withLock { $0 }
    }

    /// The requests that change something on GitHub.
    var writes: [Request] {
        self.requests.filter { $0.method != "GET" }
    }

    func request(method: String, path: String, paginated: Bool, body: Data?) throws(GitHubError) -> Data {
        self.recorded.withLock { $0.append(Request(method: method, path: path, body: body)) }
        guard !self.failing.contains(path) else { throw .request(path: path, status: 1) }
        guard method == "GET" else { return Data("{}".utf8) }
        guard let json = self.responses[path] else { throw .request(path: path, status: 1) }
        return Data((paginated ? "[\(json)]" : json).utf8)
    }
}
