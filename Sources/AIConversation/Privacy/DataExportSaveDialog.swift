//
//  DataExportSaveDialog.swift
//  AIConversation
//

import SwiftUI

/// Opens the system save dialog over the modified view once an export has been downloaded. The
/// dialog moves the file, so saving it leaves no copy in the app.
struct DataExportSaveDialog: ViewModifier {

    @Bindable var dataExport: DataExportController

    func body(content: Content) -> some View {
        content.fileMover(
            isPresented: self.$dataExport.isChoosingDestination,
            file: self.dataExport.file,
            onCompletion: { self.dataExport.finishSaving($0) },
            onCancellation: { self.dataExport.cancelSaving() }
        )
    }
}
