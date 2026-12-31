//
//  BannerCard.swift
//  AIConversation
//

import SwiftUI
import AIConversationEngine

/// One banner: its text, its link and, when the visitor may hide it, a dismiss control.
struct BannerCard: View {

    @Environment(\.appearance) private var appearance
    @Environment(\.openURL) private var openURL

    let banner: ChatBanner
    let onDismiss: () -> Void

    var body: some View {
        let colors = Colors(banner: self.banner, theme: self.appearance.theme)
        HStack(spacing: self.appearance.spacing.units(2)) {
            Text(self.banner.message)
                .font(self.appearance.font(size: 13))
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.vertical, self.appearance.spacing.units(3))

            if let link = self.banner.link {
                self.linkButton(link)
            }
            if self.banner.dismissible {
                self.dismissButton
            }
        }
        .padding(.leading, self.appearance.spacing.units(4))
        .padding(.trailing, self.appearance.spacing.units(self.banner.dismissible ? 1 : 4))
        .foregroundStyle(colors.foreground)
        .background(colors.fill, in: RoundedRectangle(cornerRadius: self.appearance.spacing.units(3)))
    }

    private func linkButton(_ link: ChatBanner.Link) -> some View {
        let isButton = self.banner.ctaStyle == .button
        return Button {
            self.openURL(link.url)
        } label: {
            Text(link.label)
                .font(self.appearance.font(size: 13, weight: .medium))
                .underline(!isButton)
                .lineLimit(2)
                .padding(.horizontal, self.appearance.spacing.units(isButton ? 3 : 0))
                .padding(.vertical, self.appearance.spacing.units(isButton ? 1 : 0))
                .overlay { if isButton { Capsule().strokeBorder(lineWidth: 1) } }
                .minimumTouchTarget()
        }
        .buttonStyle(.plain)
        .accessibilityHint(L10n.bannerLinkHint.string)
    }

    private var dismissButton: some View {
        Button(action: self.onDismiss) {
            ChatAppearance.Symbol.close
                .font(.system(size: 14, weight: .semibold))
                .minimumTouchTarget()
        }
        .buttonStyle(.plain)
        .accessibilityLabel(L10n.bannerDismiss.string)
    }
}

extension BannerCard {

    /// A banner's colors. A missing one takes the chatbot's accent, or the color drawn on it. When
    /// either is set but doesn't parse, both do, so the text is never drawn on a fill it wasn't
    /// chosen for.
    struct Colors: Equatable {
        let fill: Color
        let foreground: Color

        init(banner: ChatBanner, theme: ChatAppearance.Theme) {
            let accent = theme.accent
            let onAccent = theme.sendIcon ?? theme.accentForeground
            if let fill = Self.color(banner.backgroundColor, fallback: accent),
               let foreground = Self.color(banner.textColor, fallback: onAccent) {
                self.fill = fill
                self.foreground = foreground
            } else {
                self.fill = accent
                self.foreground = onAccent
            }
        }

        /// The parsed color, `fallback` when none is set, or `nil` when it doesn't parse.
        private static func color(_ hex: String?, fallback: Color) -> Color? {
            guard let hex else { return fallback }
            return Color(hex: hex)
        }
    }
}
