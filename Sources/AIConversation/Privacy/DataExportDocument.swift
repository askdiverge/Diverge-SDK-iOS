//
//  DataExportDocument.swift
//  AIConversation
//

import SwiftUI
import UniformTypeIdentifiers

/// The visitor's data export as the system save dialog writes it: the JSON the backend sent,
/// unchanged.
struct DataExportDocument: FileDocument, Equatable {

    static let readableContentTypes: [UTType] = [.json]

    /// The name the save dialog suggests; the visitor can change it.
    static let suggestedName = "diverge-export"

    let data: Data

    init(data: Data) {
        self.data = data
    }

    init(configuration: ReadConfiguration) throws {
        self.data = configuration.file.regularFileContents ?? Data()
    }

    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: self.data)
    }
}
