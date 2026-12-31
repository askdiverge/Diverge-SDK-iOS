//
//  DataExportController.swift
//  AIConversation
//

import Foundation
import AIConversationEngine

/// Downloads the visitor's data (`GET /export`) and holds it in memory until the system save dialog
/// has written it where the visitor chose.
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
    private(set) var document: DataExportDocument?
    /// Whether the save dialog is up. The dialog clears it when it closes.
    var isChoosingDestination = false

    @ObservationIgnored private let fetchExport: Fetcher

    init(fetchExport: @escaping Fetcher) {
        self.fetchExport = fetchExport
    }

    /// Downloads the export and opens the save dialog. A failure shows on the sheet, where the
    /// visitor can try again; a 401 escapes as ``ChatView/SessionEnded``. A download cancelled with
    /// its task changes nothing, because ``clear()`` has already reset the sheet.
    func fetch() async throws(ChatView.SessionEnded) {
        guard !self.isFetching, !self.isChoosingDestination else { return }
        self.outcome = nil
        self.isFetching = true
        do {
            let data = try await self.fetchExport()
            guard !Task.isCancelled else { return }
            self.isFetching = false
            self.document = DataExportDocument(data: data)
            self.isChoosingDestination = true
        } catch {
            guard !Task.isCancelled else { return }
            self.isFetching = false
            if case ChatServiceError.sessionExpired = error { throw ChatView.SessionEnded() }
            self.outcome = .failed
        }
    }

    /// The save dialog wrote the document, or could not.
    func finishSaving(_ result: Result<URL, any Error>) {
        self.document = nil
        self.outcome = switch result {
        case .success: .saved
        case .failure: .failed
        }
    }

    /// The visitor closed the save dialog without saving.
    func cancelSaving() {
        self.document = nil
    }

    /// Forgets the export and its outcome when the privacy sheet closes.
    func clear() {
        self.isFetching = false
        self.outcome = nil
        self.document = nil
        self.isChoosingDestination = false
    }
}
