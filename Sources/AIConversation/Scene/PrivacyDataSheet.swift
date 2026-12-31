//
//  PrivacyDataSheet.swift
//  AIConversation
//
//  Created by Daniel Wennberg on 2026-07-29.
//

import SwiftUI

/// The mutually-exclusive sheets reachable from the chat input's privacy control.
enum PrivacyDataDestination: Identifiable {
    case privacy
    case delete

    var id: Self { self }
}

/// Owns the privacy sheets' presentation — the exclusive A/B routing, the row actions, the
/// content-hugging height, and the drag indicator — so the presenting view stays free of it.
struct PrivacyDataSheetModifier: ViewModifier {

    @Binding var destination: PrivacyDataDestination?

    /// Opens the privacy policy, surfaced by the privacy sheet's row.
    let onOpenPrivacy: () -> Void

    /// Whether the privacy sheet has the download row.
    let offersDataDownload: Bool

    /// Downloads the visitor's data, surfaced by the privacy sheet's row.
    let dataExport: DataExportController

    /// Ends the chat after the download found the visitor session expired (401).
    let onSessionExpired: () -> Void

    /// Whether the delete sheet's confirm action can run now.
    let canDeleteData: Bool

    /// The host's delete hook, surfaced by the delete sheet's confirm action.
    let onDeleteData: () async throws -> Void

    /// Shared across both sheets — only one is ever presented, so a single measured height serves.
    @State private var contentHeight: CGFloat?
    @State private var isLoading = false
    @State private var deletionFailed = false
    @State private var exportTask: Task<Void, Never>?
    @State private var afterDismiss: (() -> Void)?

    private var detents: Set<PresentationDetent> {
        if let contentHeight = self.contentHeight, contentHeight > 0 {
            [.height(contentHeight)]
        } else {
            [.medium]
        }
    }

    func body(content: Content) -> some View {
        content.sheet(item: self.$destination, onDismiss: self.runAfterDismiss) { destination in
            self.sheet(for: destination)
                .disabled(self.isLoading)
                .modifier(LoadingOverlay(isLoading: self.isLoading || self.dataExport.isFetching))
                .onGeometryChange(for: CGFloat.self) { proxy in
                    proxy.size.height
                } action: { height in
                    self.contentHeight = height
                }
                .presentationDetents(self.detents)
                .presentationDragIndicator(.visible)
                // The sheet is where the visitor hears that their delete failed.
                .interactiveDismissDisabled(self.isLoading)
        }
    }

    @ViewBuilder
    private func sheet(for destination: PrivacyDataDestination) -> some View {
        switch destination {
        case .privacy:
            PrivacyDataView(
                onPrivacy: {
                    // The policy opens once the sheet has closed, so the host's navigation lands on top.
                    self.afterDismiss = self.onOpenPrivacy
                    self.destination = nil
                },
                onExport: self.offersDataDownload ? { self.exportData() } : nil,
                onDelete: {
                    // Swap the presented sheet, dismiss privacy, present delete.
                    self.destination = .delete
                },
                exportOutcome: self.dataExport.outcome
            )
            .modifier(DataExportSaveDialog(dataExport: self.dataExport))

        case .delete:
            DeleteDataView(canConfirm: self.canDeleteData, hasFailed: self.deletionFailed, onConfirm: {
                Task {
                    self.isLoading = true
                    self.deletionFailed = false
                    defer { self.isLoading = false }
                    do {
                        try await self.onDeleteData()
                        self.destination = nil
                    } catch {
                        // The sheet stays open, so the visitor can try again.
                        self.deletionFailed = true
                    }
                }
            })
        }
    }

    private func exportData() {
        // VoiceOver can still reach the row beneath the spinner. A second download would take the
        // task that closing the sheet cancels.
        guard self.exportTask == nil else { return }
        self.exportTask = Task {
            do {
                try await self.dataExport.fetch()
                if !Task.isCancelled { self.exportTask = nil }
            } catch {
                if Task.isCancelled, self.destination == nil {
                    self.onSessionExpired()
                } else {
                    // The session-ended alert needs the sheet gone.
                    self.afterDismiss = self.onSessionExpired
                    self.destination = nil
                }
            }
        }
    }

    private func runAfterDismiss() {
        self.deletionFailed = false
        self.exportTask?.cancel()
        self.exportTask = nil
        self.dataExport.clear()
        self.afterDismiss?()
        self.afterDismiss = nil
    }
}
