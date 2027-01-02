//
//  AIChat.swift
//  AIConversation
//
//  Created by Daniel Wennberg on 2026-06-17.
//

import Foundation
import SwiftUI
import AIConversationEngine
#if canImport(UIKit)
import UIKit
#endif

/// Diverge-operated Chatbot API deployments.
public enum DivergeAPI {

    /// Which Diverge backend the SDK talks to. The SDK only works against Diverge's own
    /// deployments, so hosts pick an environment and the SDK owns the URLs.
    public enum Environment: Sendable, Hashable {
        /// The live API. The default — a host that says nothing gets production.
        case production
        /// The shared development API: the same contract as production, for integrating
        /// against backend changes before they are released.
        case development

        var baseURL: URL {
            switch self {
            case .production: ChatService.productionBaseURL
            case .development: ChatService.developmentBaseURL
            }
        }
    }
}

/// Public entry point for the conversational-search chat SDK.
///
/// Configure it with a ``Configuration`` of host-provided hooks.
/// Mint the chat UI with ``makeView()`` / ``makeViewController()``.
/// The conversation session lives as long as the instance that
/// produced the view, so the caller owns the instance.
///
/// Two equivalent ways to construct it:
/// ```swift
/// // Shared config, registered once (typically at launch):
/// AIChat.configure(.init(tokenProvider: { ... }, resetConversation: { ... }, deleteData: { ... }))
/// let chat = AIChat()
///
/// // Or direct:
/// let chat = AIChat(.init(tokenProvider: { ... }, resetConversation: { ... }, deleteData: { ... }))
/// ```
///
/// The SDK never sees the API key and does not persist the token to disk.
/// Session continuity across launches is the host's responsibility.
@MainActor
public final class AIChat {

    private static var sharedConfiguration: Configuration?
    /// Instances minted from the shared configuration are one app-wide chat, so its visitor, and
    /// what the chat remembers about them, outlives each of them.
    private static var sharedVisitorSession = VisitorSession()

    private let configuration: Configuration
    private let visitorSession: VisitorSession
    /// The service of the visitor in `serviceVisitorID`. It holds their token, so another visitor
    /// gets a new one.
    private var visitorService: ChatService
    private var serviceVisitorID: UUID

    /// Registers shared configuration for the no-argument ``init()``. Stores the config
    /// only — it neither returns nor retains an instance. Call once, typically at launch.
    public static func configure(_ configuration: Configuration) {
        Self.sharedConfiguration = configuration
        Self.sharedVisitorSession = VisitorSession()
    }

    /// Direct initialisation — equivalent to ``configure(_:)`` followed by ``init()``, except that
    /// the chat belongs to this instance alone: whether it has been rated, and the chat a view
    /// minted from it shows.
    public convenience init(_ configuration: Configuration) {
        self.init(configuration: configuration, visitorSession: VisitorSession())
    }

    private init(configuration: Configuration, visitorSession: VisitorSession) {
        self.configuration = configuration
        self.visitorSession = visitorSession
        // The  hooks wire straight to the service / token store.
        self.visitorService = Self.makeService(for: configuration, visitorSession: visitorSession)
        self.serviceVisitorID = visitorSession.visitor.id
    }

    /// Picks up the configuration registered via ``configure(_:)``. Calling this before
    /// `configure()` is a programmer error and traps.
    public convenience init() {
        guard let configuration = Self.sharedConfiguration else {
            preconditionFailure("AIChat() requires AIChat.configure(_:) to be called first.")
        }
        self.init(configuration: configuration, visitorSession: Self.sharedVisitorSession)
    }

    /// Tells the chat that the visitor has changed, such as after a login or logout. Call it once
    /// `tokenProvider` returns the new visitor's token.
    ///
    /// The chat drops the token it holds and everything it remembers about the visitor who left:
    /// their conversation on screen, unsent text and photos, and metadata still waiting to be sent.
    /// A chat on screen starts again at once and asks `tokenProvider` for the token; otherwise the
    /// next one shown does. Set the new visitor's metadata after this call. The backend resets and
    /// closes nothing, so a visitor who returns finds their conversation, and an open livechat
    /// session, as they left it.
    ///
    /// Call it on any instance made with ``init()`` to reach every chat of the shared configuration;
    /// on one made with ``init(_:)`` it reaches that instance's chats.
    public func invalidateSession() {
        self.visitorSession.invalidate()
    }
}

extension AIChat {

    var ratingSession: RatingSession { self.visitorSession.visitor.ratingSession }

    var liveCards: LiveCards { self.visitorSession.visitor.liveCards }

    var sessionMetadata: SessionMetadataQueue { self.visitorSession.visitor.sessionMetadata }

    /// The service the current visitor's chats share, and with it their token.
    var service: ChatService {
        let visitorID = self.visitorSession.visitor.id
        if self.serviceVisitorID != visitorID {
            self.visitorService = Self.makeService(for: self.configuration, visitorSession: self.visitorSession)
            self.serviceVisitorID = visitorID
        }
        return self.visitorService
    }
}

public extension AIChat {

    /// The owner of the navigation bar that shows the chat's title and toolbar items.
    enum NavigationBarOwner: Sendable {
        /// The chat shows its own navigation bar.
        case chat
        /// The host's navigation bar shows the chat's title and toolbar items.
        case host
    }

    /// The chat UI as a SwiftUI view. The session is tied to this instance.
    /// Presentation (sheet, cover, push) is the caller's responsibility.
    /// - Parameter navigationBarOwner: The owner of the navigation bar that shows the chat's title and
    ///   toolbar items. Pass ``NavigationBarOwner/host`` when the chat is pushed onto a navigation stack.
    func makeView(navigationBarOwner: NavigationBarOwner = .chat) -> some View {
        VisitorChatView(
            session: self.visitorSession,
            navigationBarOwner: navigationBarOwner,
            openURL: self.openURL
        ) { visitor in
            self.makeChat(for: visitor, navigationBarOwner: navigationBarOwner)
        }
        .equatable()
    }

    private func makeChat(
        for visitor: VisitorSession.Visitor,
        navigationBarOwner: NavigationBarOwner
    ) -> ChatView {
        let service = self.service
        return ChatView(
            viewModel: .init(
                service: service,
                contextProvider: self.configuration.contextProvider,
                conversationFlow: self.configuration.conversationFlow,
                attachments: self.configuration.attachments,
                features: self.configuration.features,
                fontFamily: self.configuration.fontFamily,
                onClose: self.configuration.onClose,
                onLivechatSessionChange: self.configuration.onLivechatSessionChange,
                conversationRatingMode: self.configuration.rating,
                ratingSession: visitor.ratingSession,
                liveCards: visitor.liveCards,
                dismissedBanners: visitor.dismissedBanners,
                sessionMetadata: visitor.sessionMetadata,
                dependencies: .live(service: service)
            ),
            navigationBarOwner: navigationBarOwner
        )
    }

#if canImport(UIKit)
    /// The chat UI wrapped in a hosting controller, for UIKit callers.
    /// Presentation (sheet, cover, push) is the caller's responsibility.
    /// - Parameter navigationBarOwner: The owner of the navigation bar that shows the chat's title and
    ///   toolbar items. Pass ``NavigationBarOwner/host`` when the controller is pushed onto a
    ///   `UINavigationController`.
    func makeViewController(navigationBarOwner: NavigationBarOwner = .chat) -> UIHostingController<some View> {
        let controller = UIHostingController(rootView: self.makeView(navigationBarOwner: navigationBarOwner))
        if navigationBarOwner == .chat {
            controller.sheetPresentationController?.prefersGrabberVisible = true
        }
        return controller
    }
#endif

    private var openURL: OpenURLAction {
        OpenURLAction { url in
            guard let onOpenLink = self.configuration.onOpenLink else { return .systemAction }
            onOpenLink(url)
            return .handled
        }
    }
}

public extension AIChat {

    /// The direction the conversation flows.
    enum ConversationFlow {
        /// A send lifts the user turn to the top and the reply free-flows into the space beneath it.
        case topDown
        /// Classic chat: new turns land at the bottom and the list follows the newest.
        case bottomUp
    }

    /// Attachment sources offered in the composer and on `request_image_upload` prompts.
    /// ``disabled`` hides attach and drops those prompts. ``photoLibrary`` uses SwiftUI
    /// `PhotosPicker` (out-of-process — no photo permission prompt).
    enum Attachments: Sendable {
        /// No attach control — text only.
        case disabled
        /// A photo-library picker (`PhotosPicker`).
        case photoLibrary
    }

    /// Whether closing the chat first asks the visitor to rate the conversation (`POST /rate`).
    /// The close control shows when ``Configuration`` has `onClose`. A livechat session with a
    /// rating of its own is rated through its own prompt when it closes while the chat is open, and
    /// closing after that prompt, or after the visitor rated the session, goes straight to the host.
    enum Rating: Sendable {
        /// Ask for a 1–5 rating on close once the visitor has written in the conversation and
        /// hasn't rated it yet.
        case enabled
        /// Close without asking.
        case disabled
    }

    /// The host-provided hooks the SDK is configured with. This is the single injection
    /// surface,  both ``AIChat/configure(_:)`` and ``AIChat/init(_:)`` take it.
    ///
    /// The three hooks (`tokenProvider`, `resetConversation`, `deleteData`) are required —
    /// the SDK is not correctly configured without them (Control Plane: Identity, Minting, Invalidation).
    /// SDK is pure (Data plane) to avoid split Token Ownership, Distributed State with Async Reconciliation and Structural Inversion.
    ///
    /// The enhancement hooks (`contextProvider`, `onOpenLink`, `onClose`, `onLivechatSessionChange`)
    /// are optional and degrade gracefully when omitted.
    struct Configuration {

        let tokenProvider: @Sendable () async throws -> String
        let resetConversation: @Sendable () async throws -> String
        let deleteData: @Sendable () async throws -> Void
        let contextProvider: (@Sendable () async -> String?)?
        let onOpenLink: ((URL) -> Void)?
        /// Called on the main actor when the visitor closes the chat, after the rating prompt when
        /// one is shown. When set, the chat shows a close control.
        let onClose: (@MainActor () -> Void)?
        /// Called on the main actor when the livechat status or the connected agent changes while
        /// the chat is on screen.
        let onLivechatSessionChange: (@MainActor (LivechatSessionInfo) -> Void)?
        let conversationFlow: ConversationFlow
        /// Which Diverge backend to talk to. Defaults to ``DivergeAPI/Environment/production``.
        let environment: DivergeAPI.Environment
        /// Attachment sources offered in the composer. Defaults to ``Attachments/photoLibrary``.
        let attachments: Attachments
        /// Whether to prompt for a conversation rating on close. Defaults to ``Rating/enabled``.
        let rating: Rating
        /// The features the chat requests and shows. Defaults to every ``Feature``.
        let features: Set<Feature>
        /// The font family the chat draws in; `nil` for the chatbot's own font.
        let fontFamily: String?

#if os(macOS)
        /// - Parameters:
        ///   - tokenProvider: Returns the visitor's current session token. Called when this chat
        ///     has no token: at its first request, after a successful `deleteData`, after a
        ///     `resetConversation` that threw, after ``AIChat/invalidateSession()``, and after a
        ///     conversation or configuration request is rejected with 401. Until the visitor's token expires (7 days; its `exp` claim says
        ///     when), return it, so the chat continues the visitor's conversation. Once it has
        ///     expired, exchange it with `/auth/reset`, which keeps the visitor and starts a new
        ///     conversation; when there is none, or `/auth/reset` answers 401 (more than 30 days
        ///     past expiry, or after the visitor's data was deleted), mint a new visitor with `POST
        ///     /api/v1/chat/auth`. Store the new token as the visitor's current one before
        ///     returning it. A token the API refuses keeps the chat's requests failing until this
        ///     returns one the API accepts; with webhook delivery configured for the chatbot,
        ///     forget the stored token whose `sub` claim is the `visitor.id` of a signed
        ///     `visitor.data.deleted` event whose signature checks out.
        ///     [API ref](https://docs.askdiverge.ai/api#chatbot-api/tag/visitor-auth/POST/api/v1/chat/auth)
        ///   - resetConversation: Called when the visitor starts a new conversation. Exchange the
        ///     current token with `POST /api/v1/chat/auth/reset`, which keeps the visitor and
        ///     starts an empty conversation, or mint a new visitor with `POST /api/v1/chat/auth`
        ///     when there is none or the exchange answers 401; store the new token as the visitor's
        ///     current one and return it.
        ///     [API ref](https://docs.askdiverge.ai/api#chatbot-api/tag/visitor-auth/POST/api/v1/chat/auth/reset)
        ///   - deleteData: Called when the visitor deletes their data. Delete the data of the
        ///     visitor whose token you hold with `DELETE /api/v1/chat` and that token as the
        ///     bearer, which deletes only the visitor that token belongs to; if that answers 401,
        ///     exchange the token with `/auth/reset` and try once more with the new one. Once the
        ///     deletion succeeds, forget the stored token before returning: the API no longer
        ///     accepts it, and the next `tokenProvider` call mints a new visitor. If there is no
        ///     stored token because this hook or a `visitor.data.deleted` event already removed it,
        ///     the data is deleted: return. Throw in every other case, so the visitor is not told
        ///     their data was deleted when your backend cannot confirm it. The delete sheet stays
        ///     open until this returns or throws, so give its requests a timeout.
        ///     [API ref](https://docs.askdiverge.ai/api#chatbot-api/tag/visitor-privacy/DELETE/api/v1/chat)
        ///   - contextProvider: The page or screen the visitor is on, resolved for each message and
        ///     request for a live agent, and when the chat opens or comes back on screen, to pick
        ///     the shop's banners for it: a path or web address is then sent as part of a URL, any
        ///     other text is not. `nil` → no context sent. Intended for non-identifying context (SKU, category, screen name); it
        ///     is forwarded verbatim to the backend, so the host must not pass PII through it and
        ///     owns the privacy declaration for anything identifying it chooses to send.
        ///   - onOpenLink: Receives tapped in-message links and attachment downloads for the host
        ///     to route. Attachment links are signed and short-lived; opening them in-app keeps
        ///     them out of the browser's history. Absent → default OS open.
        ///   - onClose: Called on the main actor when the visitor closes the chat, after the rating
        ///     prompt when one is shown. When set, the chat shows a close control.
        ///   - onLivechatSessionChange: Called on the main actor when the livechat status or the
        ///     connected agent changes while the chat is on screen, so the host can show the agent
        ///     in its own UI and know a session was open when the visitor closed the chat.
        ///   - environment: Which Diverge backend to talk to. Defaults to production.
        ///   - attachments: Where the visitor's photos come from when `features` holds
        ///     ``Feature/photos``. Defaults to ``Attachments/photoLibrary``. ``Attachments/disabled``
        ///     also switches photos off.
        ///   - rating: Whether to prompt for a **conversation** rating (`POST /rate`) on close when
        ///     `features` holds ``Feature/conversationRating``. Defaults to ``Rating/enabled``.
        ///     ``Rating/disabled`` also switches the prompt off.
        ///   - features: The features the chat offers, the one place to switch each on or off.
        ///     Defaults to every ``Feature`` this SDK supports, including those a later SDK version
        ///     adds. A feature that is set up in the Diverge dashboard is offered to the visitor
        ///     when it is in this set and switched on there.
        ///   - fontFamily: The family name of the font the chat draws in, such as the one your app
        ///     bundles, in place of the font set for the chatbot in the Diverge dashboard, which the
        ///     chat then does not download. The font must be registered in the app; a name the
        ///     system does not know draws in the system font. `nil` uses the chatbot's font.
        public init(
            tokenProvider: @escaping @Sendable () async throws -> String,
            resetConversation: @escaping @Sendable () async throws -> String,
            deleteData: @escaping @Sendable () async throws -> Void,
            contextProvider: (@Sendable () async -> String?)? = nil,
            onOpenLink: ((URL) -> Void)? = nil,
            onClose: (@MainActor () -> Void)? = nil,
            onLivechatSessionChange: (@MainActor (LivechatSessionInfo) -> Void)? = nil,
            environment: DivergeAPI.Environment = .production,
            attachments: Attachments = .photoLibrary,
            rating: Rating = .enabled,
            features: Set<Feature> = Set(Feature.allCases),
            fontFamily: String? = nil
        ) {
            self.tokenProvider = tokenProvider
            self.resetConversation = resetConversation
            self.deleteData = deleteData
            self.contextProvider = contextProvider
            self.onOpenLink = onOpenLink
            self.onClose = onClose
            self.onLivechatSessionChange = onLivechatSessionChange
            self.conversationFlow = .bottomUp
            self.environment = environment
            self.attachments = attachments
            self.rating = rating
            self.features = features
            self.fontFamily = fontFamily
        }
#else
        /// - Parameters:
        ///   - tokenProvider: Returns the visitor's current session token. Called when this chat
        ///     has no token: at its first request, after a successful `deleteData`, after a
        ///     `resetConversation` that threw, after ``AIChat/invalidateSession()``, and after a
        ///     conversation or configuration request is rejected with 401. Until the visitor's token expires (7 days; its `exp` claim says
        ///     when), return it, so the chat continues the visitor's conversation. Once it has
        ///     expired, exchange it with `/auth/reset`, which keeps the visitor and starts a new
        ///     conversation; when there is none, or `/auth/reset` answers 401 (more than 30 days
        ///     past expiry, or after the visitor's data was deleted), mint a new visitor with `POST
        ///     /api/v1/chat/auth`. Store the new token as the visitor's current one before
        ///     returning it. A token the API refuses keeps the chat's requests failing until this
        ///     returns one the API accepts; with webhook delivery configured for the chatbot,
        ///     forget the stored token whose `sub` claim is the `visitor.id` of a signed
        ///     `visitor.data.deleted` event whose signature checks out.
        ///     [API ref](https://docs.askdiverge.ai/api#chatbot-api/tag/visitor-auth/POST/api/v1/chat/auth)
        ///   - resetConversation: Called when the visitor starts a new conversation. Exchange the
        ///     current token with `POST /api/v1/chat/auth/reset`, which keeps the visitor and
        ///     starts an empty conversation, or mint a new visitor with `POST /api/v1/chat/auth`
        ///     when there is none or the exchange answers 401; store the new token as the visitor's
        ///     current one and return it.
        ///     [API ref](https://docs.askdiverge.ai/api#chatbot-api/tag/visitor-auth/POST/api/v1/chat/auth/reset)
        ///   - deleteData: Called when the visitor deletes their data. Delete the data of the
        ///     visitor whose token you hold with `DELETE /api/v1/chat` and that token as the
        ///     bearer, which deletes only the visitor that token belongs to; if that answers 401,
        ///     exchange the token with `/auth/reset` and try once more with the new one. Once the
        ///     deletion succeeds, forget the stored token before returning: the API no longer
        ///     accepts it, and the next `tokenProvider` call mints a new visitor. If there is no
        ///     stored token because this hook or a `visitor.data.deleted` event already removed it,
        ///     the data is deleted: return. Throw in every other case, so the visitor is not told
        ///     their data was deleted when your backend cannot confirm it. The delete sheet stays
        ///     open until this returns or throws, so give its requests a timeout.
        ///     [API ref](https://docs.askdiverge.ai/api#chatbot-api/tag/visitor-privacy/DELETE/api/v1/chat)
        ///   - contextProvider: The page or screen the visitor is on, resolved for each message and
        ///     request for a live agent, and when the chat opens or comes back on screen, to pick
        ///     the shop's banners for it: a path or web address is then sent as part of a URL, any
        ///     other text is not. `nil` → no context sent. Intended for non-identifying context (SKU, category, screen name); it
        ///     is forwarded verbatim to the backend, so the host must not pass PII through it and
        ///     owns the privacy declaration for anything identifying it chooses to send.
        ///   - onOpenLink: Receives tapped in-message links and attachment downloads for the host
        ///     to route. Attachment links are signed and short-lived; opening them in-app keeps
        ///     them out of the browser's history. Absent → default OS open.
        ///   - onClose: Called on the main actor when the visitor closes the chat, after the rating
        ///     prompt when one is shown. When set, the chat shows a close control.
        ///   - onLivechatSessionChange: Called on the main actor when the livechat status or the
        ///     connected agent changes while the chat is on screen, so the host can show the agent
        ///     in its own UI and know a session was open when the visitor closed the chat.
        ///   - conversationFlow: The layout the conversation flows in. Defaults to ``ConversationFlow/topDown``.
        ///   - environment: Which Diverge backend to talk to. Defaults to production.
        ///   - attachments: Where the visitor's photos come from when `features` holds
        ///     ``Feature/photos``. Defaults to ``Attachments/photoLibrary``. ``Attachments/disabled``
        ///     also switches photos off.
        ///   - rating: Whether to prompt for a **conversation** rating (`POST /rate`) on close when
        ///     `features` holds ``Feature/conversationRating``. Defaults to ``Rating/enabled``.
        ///     ``Rating/disabled`` also switches the prompt off.
        ///   - features: The features the chat offers, the one place to switch each on or off.
        ///     Defaults to every ``Feature`` this SDK supports, including those a later SDK version
        ///     adds. A feature that is set up in the Diverge dashboard is offered to the visitor
        ///     when it is in this set and switched on there.
        ///   - fontFamily: The family name of the font the chat draws in, such as the one your app
        ///     bundles, in place of the font set for the chatbot in the Diverge dashboard, which the
        ///     chat then does not download. The font must be registered in the app; a name the
        ///     system does not know draws in the system font. `nil` uses the chatbot's font.
        public init(
            tokenProvider: @escaping @Sendable () async throws -> String,
            resetConversation: @escaping @Sendable () async throws -> String,
            deleteData: @escaping @Sendable () async throws -> Void,
            contextProvider: (@Sendable () async -> String?)? = nil,
            onOpenLink: ((URL) -> Void)? = nil,
            onClose: (@MainActor () -> Void)? = nil,
            onLivechatSessionChange: (@MainActor (LivechatSessionInfo) -> Void)? = nil,
            conversationFlow: ConversationFlow = .topDown,
            environment: DivergeAPI.Environment = .production,
            attachments: Attachments = .photoLibrary,
            rating: Rating = .enabled,
            features: Set<Feature> = Set(Feature.allCases),
            fontFamily: String? = nil
        ) {
            self.tokenProvider = tokenProvider
            self.resetConversation = resetConversation
            self.deleteData = deleteData
            self.contextProvider = contextProvider
            self.onOpenLink = onOpenLink
            self.onClose = onClose
            self.onLivechatSessionChange = onLivechatSessionChange
            self.conversationFlow = conversationFlow
            self.environment = environment
            self.attachments = attachments
            self.rating = rating
            self.features = features
            self.fontFamily = fontFamily
        }
#endif
    }
}
