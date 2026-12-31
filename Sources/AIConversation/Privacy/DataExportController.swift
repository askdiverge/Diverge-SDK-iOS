//
//  DataExportController.swift
//  AIConversation
//

import Foundation
import AIConversationEngine

/// Downloads the visitor's data (`GET /export`) and hands it to the system save dialog as a
/// temporary file, which is gone once the dialog closes.
@MainActor
@Observable
final class DataExportController {

    typealias Fetcher = @Sendable () async throws -> Data

    /// How the last download ended, shown on the privacy sheet.
    enum Outcome: Equatable {
        case saved
        case failed
    }

    private(set) var isFetching = false
    private(set) var outcome: Outcome?
    /// The downloaded export while the save dialog is up.
    private(set) var file: URL?
    /// Whether the save dialog is up. The dialog clears it when it closes.
    var isChoosingDestination = false

    @ObservationIgnored private let fetchExport: Fetcher
    @ObservationIgnored private let exportFile: DataExportFile

    init(fetchExport: @escaping Fetcher, exportFile: DataExportFile = DataExportFile()) {
        self.fetchExport = fetchExport
        self.exportFile = exportFile
    }

    /// The host can take the chat off screen with the dialog or the download still up, and then
    /// nothing else deletes the file.
    deinit {
        self.exportFile.remove()
    }

    /// Downloads the export and opens the save dialog. A failure shows on the sheet, where the
    /// visitor can try again; a 401 escapes as ``ChatView/SessionEnded``, also when the sheet closed
    /// first, because the session is over either way. A download cancelled with its task changes
    /// nothing else, because ``clear()`` has already reset the sheet.
    func fetch() async throws(ChatView.SessionEnded) {
        guard !self.isFetching, !self.isChoosingDestination else { return }
        self.outcome = nil
        self.isFetching = true
        do {
            let data = try await self.fetchExport()
            guard !Task.isCancelled else { return }
            self.file = try self.exportFile.write(data)
            self.isFetching = false
            self.isChoosingDestination = true
        } catch {
            if !Task.isCancelled { self.isFetching = false }
            if case ChatServiceError.sessionExpired = error { throw ChatView.SessionEnded() }
            guard !Task.isCancelled else { return }
            self.outcome = .failed
        }
    }

    /// The save dialog moved the file, or could not.
    func finishSaving(_ result: Result<URL, any Error>) {
        self.discardFile()
        self.outcome = switch result {
        case .success: .saved
        case .failure: .failed
        }
    }

    /// The visitor closed the save dialog without saving.
    func cancelSaving() {
        self.discardFile()
    }

    /// Forgets the export and its outcome when the privacy sheet closes.
    func clear() {
        self.isFetching = false
        self.outcome = nil
        self.isChoosingDestination = false
        self.discardFile()
    }

    private func discardFile() {
        self.file = nil
        self.exportFile.remove()
    }
}
