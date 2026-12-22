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
    /// Instances minted from the shared configuration are one app-wide chat, so whether it has
    /// been rated, the cards that arrived live and the identity of its view outlive each of them.
    private static var sharedRatingSession = RatingSession()
    private static var sharedLiveCards = LiveCards()
    private static var sharedSessionMetadata = SessionMetadataQueue()
    private static var sharedViewIdentity = UUID()

    private let configuration: Configuration
    private let service: ChatService
    let ratingSession: RatingSession
    let liveCards: LiveCards
    /// Metadata the host set, waiting for a session to send it to.
    let sessionMetadata: SessionMetadataQueue
    /// The identity of the views this chat mints, so a view a host builds from another chat in the
    /// same place starts that chat's session.
    private let viewIdentity: UUID

    /// Registers shared configuration for the no-argument ``init()``. Stores the config
    /// only — it neither returns nor retains an instance. Call once, typically at launch.
    public static func configure(_ configuration: Configuration) {
        Self.sharedConfiguration = configuration
        Self.sharedRatingSession = RatingSession()
        Self.sharedLiveCards = LiveCards()
        Self.sharedSessionMetadata = SessionMetadataQueue()
        Self.sharedViewIdentity = UUID()
    }

    /// Direct initialisation — equivalent to ``configure(_:)`` followed by ``init()``, except that
    /// the chat belongs to this instance alone: whether it has been rated, and the chat a view
    /// minted from it shows.
    public convenience init(_ configuration: Configuration) {
        self.init(
            configuration: configuration,
            ratingSession: RatingSession(),
            liveCards: LiveCards(),
            sessionMetadata: SessionMetadataQueue(),
            viewIdentity: UUID()
        )
    }

    private init(
        configuration: Configuration,
        ratingSession: RatingSession,
        liveCards: LiveCards,
        sessionMetadata: SessionMetadataQueue,
        viewIdentity: UUID
    ) {
        self.configuration = configuration
        self.ratingSession = ratingSession
        self.liveCards = liveCards
        self.sessionMetadata = sessionMetadata
        self.viewIdentity = viewIdentity
        // The  hooks wire straight to the service / token store.
        self.service = Self.makeService(for: configuration)
    }

    /// Picks up the configuration registered via ``configure(_:)``. Calling this before
    /// `configure()` is a programmer error and traps.
    public convenience init() {
        guard let configuration = Self.sharedConfiguration else {
            preconditionFailure("AIChat() requires AIChat.configure(_:) to be called first.")
        }
        self.init(
            configuration: configuration,
            ratingSession: Self.sharedRatingSession,
            liveCards: Self.sharedLiveCards,
            sessionMetadata: Self.sharedSessionMetadata,
            viewIdentity: Self.sharedViewIdentity
        )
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
        ChatView(
            viewModel: .init(
                service: self.service,
                contextProvider: self.configuration.contextProvider,
                conversationFlow: self.configuration.conversationFlow,
                attachments: self.configuration.attachments,
                features: self.configuration.features,
                onClose: self.configuration.onClose,
                onLivechatSessionChange: self.configuration.onLivechatSessionChange,
                conversationRatingMode: self.configuration.rating,
                ratingSession: self.ratingSession,
                liveCards: self.liveCards,
                sessionMetadata: self.sessionMetadata,
                dependencies: .live(service: self.service)
            ),
            navigationBarOwner: navigationBarOwner
        )
        .id(self.viewIdentity)
        .environment(\.openURL, self.openURL)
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

#if os(macOS)
        /// - Parameters:
        ///   - tokenProvider: Supplies a JWT on demand from the host.
        ///   - resetConversation: Ends the conversation and demand fresh-session token from host.
        ///   - deleteData: Ends the session and request that host wipes visitor data.
        ///   - contextProvider: Per-message page/screen context, resolved at send time.
        ///     `nil` → no context sent. Intended for non-identifying context (SKU, category, screen
        ///     name); it is forwarded verbatim to the backend, so the host must not pass PII through
        ///     it and owns the privacy declaration for anything identifying it chooses to send.
        ///   - onOpenLink: Receives tapped in-message links and attachment downloads for the host
        ///     to route. Attachment links are signed and short-lived; opening them in-app keeps
        ///     them out of the browser's history. Absent → default OS open.
        ///   - onClose: Called on the main actor when the visitor closes the chat, after the rating
        ///     prompt when one is shown. When set, the chat shows a close control.
        ///   - onLivechatSessionChange: Called on the main actor when the livechat status or the
        ///     connected agent changes while the chat is on screen, so the host can show the agent
        ///     in its own UI and know a session was open when the visitor closed the chat.
        ///   - environment: Which Diverge backend to talk to. Defaults to production.
        ///   - attachments: Attachment sources in the composer. Defaults to ``Attachments/photoLibrary``;
        ///     pass ``Attachments/disabled`` when the chatbot's flow does not handle images.
        ///   - rating: Whether to prompt for a **conversation** rating (`POST /rate`) on close.
        ///     Defaults to ``Rating/enabled``.
        ///   - features: The features the chat requests from the backend and shows. Defaults to
        ///     every ``Feature`` this SDK supports, including those a later SDK version adds; a
        ///     feature is offered to the visitor when it is in this set and switched on for the
        ///     chatbot in the Diverge dashboard.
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
            features: Set<Feature> = Set(Feature.allCases)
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
        }
#else
        /// - Parameters:
        ///   - tokenProvider: Supplies a JWT on demand from the host.
        ///   - resetConversation: Ends the conversation and demand fresh-session token from host.
        ///   - deleteData: Ends the session and request that host wipes visitor data.
        ///   - contextProvider: Per-message page/screen context, resolved at send time.
        ///     `nil` → no context sent. Intended for non-identifying context (SKU, category, screen
        ///     name); it is forwarded verbatim to the backend, so the host must not pass PII through
        ///     it and owns the privacy declaration for anything identifying it chooses to send.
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
        ///   - attachments: Attachment sources in the composer. Defaults to ``Attachments/photoLibrary``;
        ///     pass ``Attachments/disabled`` when the chatbot's flow does not handle images.
        ///   - rating: Whether to prompt for a **conversation** rating (`POST /rate`) on close.
        ///     Defaults to ``Rating/enabled``.
        ///   - features: The features the chat requests from the backend and shows. Defaults to
        ///     every ``Feature`` this SDK supports, including those a later SDK version adds; a
        ///     feature is offered to the visitor when it is in this set and switched on for the
        ///     chatbot in the Diverge dashboard.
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
            features: Set<Feature> = Set(Feature.allCases)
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
        }
#endif
    }
}
