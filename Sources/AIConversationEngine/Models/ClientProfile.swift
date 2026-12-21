//
//  ClientProfile.swift
//  AIConversationEngine
//

import Foundation

/// A chat feature a chat requests from the backend: one for each feature the host configures, with
/// contact forms and livechat together requested as customer service. The chat sends every profile it requests on each
/// authenticated call, as a comma-separated list in ``ChatService/clientProfileHeader``.
///
/// The backend grants a subset of the list and registers the assistant's tools for the granted
/// profiles only, so one conversation can combine several features while the assistant reaches
/// only for features this build has UI for. Eligibility is the backend's decision: it can grant
/// or withhold a profile per SDK platform and version or per account behind the token, and it
/// ignores values it does not know, so a newer build keeps working against an older backend.
/// Declaring features directly keeps that rule a membership check; a rule derived from
/// ``ChatService/sdkVersionHeader`` would need a version range per platform, widened on every
/// release.
///
/// A new case is added when the SDK ships UI for a new feature (for example customer service
/// with livechat and forms). Raw values are a wire contract shared with the backend and the
/// other SDKs; each value stays bound to the feature it was introduced for.
package enum ClientProfile: String, CaseIterable, Sendable {

    /// Conversational search with product cards. The backend registers the product search and
    /// recommendation tools for it.
    case productRecommendation = "product-recommendation"

    /// Customer service in the chat: ``contactForms`` and ``livechat`` together. A chat that shows
    /// both sends this value in their place; the backend keeps customer service from a build below
    /// 1.1.0 that does not request it. The Android SDK sends the same value.
    case customerService = "customer-service"

    /// Contact, support-ticket and custom forms (`show_contact_form`, `show_support_ticket`,
    /// `show_form`) and the assistant's photo requests (`request_image_upload`). A chat sends it
    /// when it shows forms with livechat off.
    case contactForms = "contact-forms"

    /// The handover to a human agent (`request_human_agent`) and the livechat session that
    /// follows. A chat sends it when it shows livechat with contact forms off.
    case livechat = "livechat"
}

extension ClientProfile {

    /// The wire form of the requested profiles: each value once, in declaration order, joined
    /// with `", "`. The order is canonical so the same request always produces the same header.
    package static func headerValue(for profiles: [ClientProfile]) -> String {
        Self.allCases
            .filter(profiles.contains)
            .map(\.rawValue)
            .joined(separator: ", ")
    }
}
