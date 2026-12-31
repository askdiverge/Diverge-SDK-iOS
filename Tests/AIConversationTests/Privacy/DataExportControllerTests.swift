//
//  DataExportControllerTests.swift
//  AIConversationTests
//

import Foundation
import Testing
@testable import AIConversation
@testable import AIConversationEngine

@Suite("DataExportController — Download my data")
@MainActor
struct DataExportControllerTests {

    nonisolated private static let export = Data(#"{"visitor_id":"v_1"}"#.utf8)
    private static let file = URL(filePath: "/chosen/diverge-export.json")

    @Test("a download opens the save dialog with the export, and saving it says so")
    func savesExport() async throws {
        let sut = Self.makeSUT { Self.export }

        try await sut.fetch()

        #expect(sut.isChoosingDestination)
        let file = try #require(sut.file)
        #expect(file.lastPathComponent == "diverge-export.json")
        #expect(try Data(contentsOf: file) == Self.export)
        #expect(!sut.isFetching)
        #expect(sut.outcome == nil)

        sut.isChoosingDestination = false
        sut.finishSaving(.success(Self.file))

        #expect(sut.outcome == .saved)
        #expect(sut.file == nil)
    }

    @Test("a failed download shows the failure and opens no dialog, and a retry clears it")
    func failedDownload() async throws {
        let attempts = Recorder<Int>()
        let sut = Self.makeSUT {
            attempts.record(1)
            if attempts.count == 1 { throw ChatServiceError.transport(.http(.unhandled(status: 500, body: Data()))) }
            return Self.export
        }

        try await sut.fetch()
        #expect(sut.outcome == .failed)
        #expect(!sut.isChoosingDestination)

        try await sut.fetch()
        #expect(sut.outcome == nil)
        #expect(sut.isChoosingDestination)
    }

    @Test("an export the dialog could not write is a failure")
    func failedSave() async throws {
        let sut = Self.makeSUT { Self.export }
        try await sut.fetch()

        sut.isChoosingDestination = false
        sut.finishSaving(.failure(CocoaError(.fileWriteOutOfSpace)))

        #expect(sut.outcome == .failed)
        #expect(sut.file == nil)
    }

    @Test("the export leaves no file behind when the dialog fails, is cancelled or goes with the sheet",
          arguments: DialogEnd.allCases)
    func leavesNoFile(end: DialogEnd) async throws {
        let sut = Self.makeSUT { Self.export }
        try await sut.fetch()
        let file = try #require(sut.file)
        #expect(FileManager.default.fileExists(atPath: file.path()))

        switch end {
        case .failed: sut.finishSaving(.failure(CocoaError(.fileWriteOutOfSpace)))
        case .cancelled: sut.cancelSaving()
        case .sheetClosed: sut.clear()
        }

        #expect(!FileManager.default.fileExists(atPath: file.path()))
        #expect(sut.file == nil)
    }

    @Test("the export goes with a chat the host closes while the dialog is up")
    func leavesNoFileWithChat() async throws {
        var sut: DataExportController? = Self.makeSUT { Self.export }
        try await sut?.fetch()
        let file = try #require(sut?.file)
        #expect(FileManager.default.fileExists(atPath: file.path()))

        sut = nil

        #expect(!FileManager.default.fileExists(atPath: file.path()))
    }

    enum DialogEnd: CaseIterable {
        case failed, cancelled, sheetClosed
    }

    @Test("closing the dialog without saving drops the export and says nothing")
    func cancelledSave() async throws {
        let sut = Self.makeSUT { Self.export }
        try await sut.fetch()

        sut.isChoosingDestination = false
        sut.cancelSaving()

        #expect(sut.outcome == nil)
        #expect(sut.file == nil)
    }

    @Test("a 401 escapes as SessionEnded and shows no failure")
    func sessionExpired() async {
        let sut = Self.makeSUT { throw ChatServiceError.sessionExpired }

        await #expect(throws: ChatView.SessionEnded.self) { try await sut.fetch() }

        #expect(sut.outcome == nil)
        #expect(!sut.isFetching)
    }

    @Test("a download the closed sheet cancelled opens no dialog when it finishes")
    func cancelledDownload() async throws {
        let gate = AsyncGate()
        let sut = Self.makeSUT {
            await gate.wait()
            return Self.export
        }
        let download = Task { try await sut.fetch() }
        try await eventually { sut.isFetching }

        download.cancel()
        sut.clear()
        await gate.open()
        _ = await download.result

        #expect(!sut.isFetching)
        #expect(!sut.isChoosingDestination)
        #expect(sut.file == nil)
        #expect(sut.outcome == nil)
    }

    @Test("a 401 found after the sheet closed still ends the session")
    func sessionExpiredAfterClosing() async throws {
        let gate = AsyncGate()
        let sut = Self.makeSUT {
            await gate.wait()
            throw ChatServiceError.sessionExpired
        }
        let download = Task { try await sut.fetch() }
        try await eventually { sut.isFetching }

        download.cancel()
        sut.clear()
        await gate.open()

        await #expect(throws: ChatView.SessionEnded.self) { try await download.value }
        #expect(sut.outcome == nil)
    }

    @Test("the sheet's copy exists in every locale")
    func copyIsLocalised() throws {
        try StringCatalog.expectKeysInEveryLocale([
            "privacy.exportEntry", "privacy.exportSaved", "privacy.exportFailed"
        ])
    }

    private static func makeSUT(
        fetchExport: @escaping DataExportController.Fetcher
    ) -> DataExportController {
        // A directory of its own, because the tests run in parallel.
        let directory = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
        return DataExportController(
            fetchExport: fetchExport,
            exportFile: DataExportFile(temporaryDirectory: directory)
        )
    }
}
