//
//  ChatBanner.swift
//  AIConversationEngine
//

import Foundation

/// A short notice the shop shows at the top of the chat. The backend picks the banners by the
/// page the visitor is on and each banner's schedule, and sends them in the order to show them.
/// [API ref](https://docs.askdiverge.ai/api#model/chatbanner)
package struct ChatBanner: Decodable, Sendable, Hashable {

    package let id: String
    package let message: String
    /// `#RRGGBB` or `#RRGGBBAA`; `nil` for the chatbot's accent color.
    package let backgroundColor: String?
    /// `#RRGGBB` or `#RRGGBBAA`; `nil` for the color drawn on the accent.
    package let textColor: String?
    /// The link's address as the backend sent it; ``link`` is the one to open.
    package let ctaUrl: String?
    package let ctaLabel: String?
    package let ctaStyle: CTAStyle?
    /// Whether the visitor may hide the banner.
    package let dismissible: Bool

    package init(
        id: String,
        message: String,
        backgroundColor: String?,
        textColor: String?,
        ctaUrl: String?,
        ctaLabel: String?,
        ctaStyle: CTAStyle?,
        dismissible: Bool
    ) {
        self.id = id
        self.message = message
        self.backgroundColor = backgroundColor
        self.textColor = textColor
        self.ctaUrl = ctaUrl
        self.ctaLabel = ctaLabel
        self.ctaStyle = ctaStyle
        self.dismissible = dismissible
    }
}

extension ChatBanner {

    /// How the shop wants the banner's link drawn, set per banner in the dashboard. A style this
    /// SDK does not know is drawn as a link.
    /// [API ref](https://docs.askdiverge.ai/api#model/chatbannerctastyle)
    package enum CTAStyle: String, ExtendableEnum, Sendable {
        case link
        case button
        case unknown
    }

    /// A banner's link, ready to draw and open.
    package struct Link: Sendable, Hashable {
        package let label: String
        package let url: URL
    }

    /// The banner's link, when it has a label and an absolute http(s) address.
    package var link: Link? {
        guard
            let label = self.ctaLabel?.trimmingCharacters(in: .whitespacesAndNewlines), !label.isEmpty,
            let raw = self.ctaUrl?.trimmingCharacters(in: .whitespacesAndNewlines),
            let url = URL(string: raw), url.host() != nil,
            let scheme = url.scheme?.lowercased(), ["http", "https"].contains(scheme)
        else {
            return nil
        }
        return Link(label: label, url: url)
    }
}

/// The banners for one page, `GET /banners`. A banner that does not decode is left out, and so is
/// one with no text.
/// [API ref](https://docs.askdiverge.ai/api#model/chatbannerlist)
package struct ChatBannerList: Decodable, Sendable {

    package let banners: [ChatBanner]

    package init(from decoder: any Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.banners = try container.decode(LossyArray<ChatBanner>.self, forKey: .banners).elements
            .filter { !$0.message.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
    }

    private enum CodingKeys: CodingKey {
        case banners
    }
}
