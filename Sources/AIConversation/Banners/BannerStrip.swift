//
//  BannerStrip.swift
//  AIConversation
//

import SwiftUI
import AIConversationEngine

/// The shop's banners, stacked above the conversation. The strip is as tall as its banners up to
/// `maxHeight` and scrolls beyond it, so the conversation keeps most of the screen in landscape,
/// with the keyboard up and at large text sizes.
struct BannerStrip: View {

    @Environment(\.appearance) private var appearance

    let banners: [ChatBanner]
    let maxHeight: CGFloat
    let onDismiss: (ChatBanner) -> Void

    @State private var contentHeight: CGFloat = 0

    var body: some View {
        ScrollView {
            VStack(spacing: self.appearance.spacing.units(2)) {
                ForEach(self.banners, id: \.self) { banner in
                    BannerCard(banner: banner, onDismiss: { self.onDismiss(banner) })
                }
            }
            .padding(.horizontal, self.appearance.spacing.units(4))
            .padding(.vertical, self.appearance.spacing.units(2))
            .onGeometryChange(for: CGFloat.self) { $0.size.height } action: { self.contentHeight = $0 }
        }
        .scrollBounceBehavior(.basedOnSize)
        .frame(height: min(self.contentHeight, self.maxHeight))
    }
}
