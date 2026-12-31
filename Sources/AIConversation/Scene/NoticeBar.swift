//
//  NoticeBar.swift
//  AIConversation
//
//  Created by Daniel Wennberg on 2026-06-26.
//

import SwiftUI

/// A full-width bar showing an icon and a message.
struct NoticeBar: View {

    @Environment(\.appearance) private var appearance

    let message: String
    let kind: Notice.Kind

    private var icon: Image {
        switch self.kind {
        case .problem: ChatAppearance.Symbol.notice
        case .confirmation: ChatAppearance.Symbol.confirmation
        }
    }

    private var foreground: Color {
        switch self.kind {
        case .problem: self.appearance.theme.errorForeground
        case .confirmation: self.appearance.theme.primaryText
        }
    }

    private var background: Color {
        switch self.kind {
        case .problem: self.appearance.theme.errorBackground
        case .confirmation: self.appearance.theme.botSurface
        }
    }

    var body: some View {
        HStack(alignment: .center, spacing: self.appearance.spacing.units(3)) {
            self.icon
                .font(.system(size: 24))

            Text(self.message)
                .font(self.appearance.font(size: 15))
                .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(self.foreground)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(self.appearance.spacing.units(4))
        .background(self.background)
    }
}
