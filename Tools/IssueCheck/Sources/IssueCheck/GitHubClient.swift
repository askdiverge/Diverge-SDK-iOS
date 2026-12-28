//
//  GitHubClient.swift
//  IssueCheck
//

import Foundation

/// The repository's REST API as the check uses it: JSON in, decoded models out, with every
/// path relative to `repos/<repository>/`. Stateless and `Sendable`.
struct GitHubClient: Sendable {

    /// The `owner/name` of the repository every path is relative to.
    let repository: String
    /// Where requests go; ``GitHubCLI`` outside tests.
    let transport: any GitHubTransport

    /// Decodes the response to `GET <path>`.
    func get<Value: Decodable>(_ path: String, as type: Value.Type = Value.self) throws(GitHubError) -> Value {
        let data = try self.transport.request(method: "GET", path: self.url(path), paginated: false, body: nil)
        return try Self.decode(Value.self, from: data, path: path)
    }

    /// Decodes every page of a list endpoint, such as `issues/12/comments?per_page=100`.
    func getAll<Element: Decodable>(_ path: String, as type: Element.Type) throws(GitHubError) -> [Element] {
        let data = try self.transport.request(method: "GET", path: self.url(path), paginated: true, body: nil)
        return try Self.decode([[Element]].self, from: data, path: path).flatMap(\.self)
    }

    /// Sends `method` to `path` with `body` as JSON, ignoring the response.
    func send(_ method: String, _ path: String, body: some Encodable) throws(GitHubError) {
        let data: Data
        do {
            data = try JSONEncoder().encode(body)
        } catch {
            throw .encoding(path: path, reason: String(describing: error))
        }
        _ = try self.transport.request(method: method, path: self.url(path), paginated: false, body: data)
    }

    /// Sends a bodiless `method`, such as `DELETE`, to `path`.
    func send(_ method: String, _ path: String) throws(GitHubError) {
        _ = try self.transport.request(method: method, path: self.url(path), paginated: false, body: nil)
    }

    /// `value` as one percent-encoded path segment, such as a label name with a colon and space.
    static func pathSegment(_ value: String) -> String {
        let unreserved = CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "-._~"))
        return value.addingPercentEncoding(withAllowedCharacters: unreserved) ?? value
    }
}

// MARK: - Paths and decoding

private extension GitHubClient {

    func url(_ path: String) -> String {
        "repos/\(self.repository)/\(path)"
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
