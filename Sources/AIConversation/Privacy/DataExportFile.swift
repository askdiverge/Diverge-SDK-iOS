//
//  DataExportFile.swift
//  AIConversation
//

import Foundation

/// The temporary file the save dialog moves to the place the visitor chose. It holds the visitor's
/// conversations, so it lives only while the dialog is up.
struct DataExportFile {

    /// The name the save dialog suggests; the visitor can change it.
    static let suggestedName = "diverge-export.json"

    /// Holds this file alone, so removing it leaves nothing behind.
    private let directory: URL

    init(temporaryDirectory: URL = FileManager.default.temporaryDirectory) {
        self.directory = temporaryDirectory.appending(path: "ai.askdiverge.export", directoryHint: .isDirectory)
    }

    /// Writes the JSON the backend sent, unchanged, and returns where.
    func write(_ data: Data) throws -> URL {
        self.remove()
        try FileManager.default.createDirectory(at: self.directory, withIntermediateDirectories: true)
        let url = self.directory.appending(path: Self.suggestedName, directoryHint: .notDirectory)
        try data.write(to: url)
        return url
    }

    /// Deletes the file, if the dialog has not moved it.
    func remove() {
        // Nothing to delete is the usual case: no export was written, or it was moved.
        try? FileManager.default.removeItem(at: self.directory)
    }
}
