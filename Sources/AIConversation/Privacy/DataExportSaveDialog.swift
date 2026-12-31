//
//  DataExportSaveDialog.swift
//  AIConversation
//

import SwiftUI
import UniformTypeIdentifiers

/// Opens the system save dialog over the modified view once an export has been downloaded.
struct DataExportSaveDialog: ViewModifier {

    @Bindable var dataExport: DataExportController

    func body(content: Content) -> some View {
        content.fileExporter(
            isPresented: self.$dataExport.isChoosingDestination,
            document: self.dataExport.document,
            contentTypes: [.json],
            defaultFilename: DataExportDocument.suggestedName,
            onCompletion: { self.dataExport.finishSaving($0) },
            onCancellation: { self.dataExport.cancelSaving() }
        )
    }
}
