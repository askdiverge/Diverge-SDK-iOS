# Diverge SDK for iOS

Open-source ecommerce SDK for **iOS**, distributed via Swift Package Manager.

> Android SDK: [Diverge-SDK-Android](https://github.com/askdiverge/Diverge-SDK-Android)

## Requirements

| | Minimum | Notes |
|--|---------|-------|
| **Host app deployment target** | **iOS 18.0+** | Runtime OS floor for apps that embed the SDK |
| **Swift toolchain (to build the package)** | Swift 6 / `swift-tools-version: 6.0` | Language mode used by the package sources |
| **Contributor / CI Xcode** | Newest stable on `macos-26` (currently Xcode 26+) | Matches GitHub Actions; not a pin to an older Xcode |

The OS deployment floor and the Swift toolchain requirement are independent. Releases follow SemVer: `1.x.y` keeps the public API and wire contract stable; patch versions fix, minor versions add, a major version is the only place a breaking change may land.

## Installation

In Xcode: **File → Add Package Dependencies…** → paste  
`https://github.com/askdiverge/Diverge-SDK-iOS.git` → version **1.1.1** (Up to Next Major).

Or in `Package.swift`:

```swift
dependencies: [
    .package(url: "https://github.com/askdiverge/Diverge-SDK-iOS.git", from: "1.1.1")
]
```

Add the **`AIConversation`** product. Prefer SemVer pins / the `v1.1.1` GitHub Release — do not track `main`.

## Usage

The SDK renders the conversation and nothing else — the host supplies the session token and data
lifecycle, and owns how the chat is presented and dismissed.

```swift
import AIConversation

let chat = AIChat(
    .init(
        tokenProvider: { try await myAuth.sessionToken() },
        resetConversation: { try await myAuth.newSessionToken() },
        deleteData: { try await myAuth.deleteVisitorData() }
    )
)

// SwiftUI
chat.makeView()

// UIKit
present(chat.makeViewController(), animated: true)

// UIKit, pushed: the host's navigation bar shows the chat's title and toolbar items
navigationController?.pushViewController(chat.makeViewController(navigationBarOwner: .host), animated: true)
```

Keep the `AIChat` for as long as its chat is on screen: create it when you present the chat, not
inside a view's `body`, where every re-render would start the chat again. You don't have to keep it
after the presentation ends unless you want the session to outlive it. Every `AIChat()` made after
`AIChat.configure(_:)` is the same app-wide chat.

## Configuration

`tokenProvider`, `resetConversation` and `deleteData` are required — the SDK never mints or stores
credentials, it calls back to the host for them. [Session tokens](#session-tokens) says what each
one should do.

**`contextProvider`** — resolved on every send, so the assistant can answer against what the user is
actually looking at rather than the message alone. Return whatever describes the current screen: the
product being viewed, the category being browsed, the order being queried.

```swift
contextProvider: { await currentScreen.assistantContext }  // "PDP · Rieker Men's shoes 13510-00 black"
```

The same value picks the banners your shop shows above the conversation, when it is the page's path
(`/sale/shoes`) or web address and nothing else. It is then also sent, as part of a URL, each time the
chat opens or comes back on screen, and a banner limited to some pages in the Diverge dashboard shows
when its URL pattern is part of it. Return the full web address if your banners link to a path, such
as `/sale`: the backend completes the link with it. Any other text goes only with the visitor's
messages and a request for a live agent, and the chat then shows the banners set for every page.

**`onOpenLink`** — links inside a reply or a banner, and agent file attachments. Left `nil`, the SDK falls back to
the system action: the URL opens in the browser and the user leaves your app. Set it to keep them
in-app and route the URL through your own deep-link handling. Attachment links carry a short-lived
download token; opening them in-app (Quick Look, `SFSafariViewController`) keeps the token out of the
browser's history and the file out of Downloads.

```swift
onOpenLink: { url in deepLinkRouter.handle(url) }
```

**`onLivechatSessionChange`** — the visitor's livechat session, while the chat is on screen: queued,
talking to an agent (with the agent's name), or ended. Use it to show the agent in your own UI, or to
offer the visitor a way back to a chat they closed mid-session. After the chat is dismissed, the last
value describes the session as it was then.

```swift
onLivechatSessionChange: { session in
    chatBadge.isVisible = session.status == .waiting || session.status == .active
}
```

**`onClose`** — shows an SDK close control. After an optional conversation rating (`POST /rate`), the
host receives the close so it can dismiss the chat. Omit it when the host owns dismissal alone
(no close button).

```swift
onClose: { dismissChat() }
```

**`rating`** — whether close asks for a conversation rating first. Defaults to `.enabled`. Pass
`.disabled`, or leave `.conversationRating` out of `features`, to call `onClose`
immediately. Livechat CSAT is separate and still offered when the
server marks feedback pending after a session ends on screen. After a livechat session that closed
with its own rating, still to give or given, close calls `onClose` without asking again. Whether the
visitor has rated is remembered in memory by the `AIChat` instance, or across instances minted from
`AIChat.configure`.
A host that builds a new `AIChat(…)` for each presentation asks again on each close, so keep the
instance, or use the shared configuration, when you use `onClose` with a rating.

```swift
rating: .disabled
```

**`attachments`** — photo sources offered in the composer and on `request_image_upload` prompts.
Defaults to `.photoLibrary` (SwiftUI `PhotosPicker`, no photo-library permission prompt and no
`NSPhotoLibraryUsageDescription` needed in the host's Info.plist). Pass
`.disabled` when the chatbot flow does not handle images — the attach control is hidden and upload
prompts are dropped. Because attach is on by default, the SDK's privacy manifest declares Photos or
videos; add it to your App Store privacy label, or pass `.disabled`. Leaving `.photos` out of
`features` does the same as `.disabled`.

```swift
attachments: .disabled
```

**`features`** — the parts of the chat your app shows, and the one place to switch each on or off.
Defaults to every `AIChat.Feature` the SDK supports, including those a later version adds. Pass a
smaller set to keep a feature out of your app while the same chatbot offers it elsewhere, such as on
your website. A feature that is set up in the Diverge dashboard reaches the visitor when it is in this
set and switched on there.

The chat asks the chat API for product recommendations, contact forms and livechat with every call,
and leaves out what arrives for one outside the set. The other features are the SDK's own: without
one, the chat doesn't offer it and makes none of its calls.

| | |
|--|--|
| `.productRecommendations` | Product cards in the assistant's replies. |
| `.contactForms` | The assistant's contact, support-ticket and custom forms, and, with `.photos`, its photo requests. |
| `.livechat` | The handover card, the livechat control and the waiting-room form shown while the visitor queues. Messages from an earlier livechat session stay in the conversation's history. |
| `.photos` | The composer's attach control and the photo fields in forms. Without it a photo field says photos are unavailable, and a form that requires one can't be submitted. |
| `.conversationRating` | The rating prompt on close. It needs `onClose`; a livechat session's own rating belongs to `.livechat`. |
| `.banners` | The shop's banners above the conversation. |
| `.dataDownload` | The privacy sheet's row that downloads the visitor's data. |

```swift
features: [.productRecommendations, .contactForms]  // forms without livechat, photos, rating, banners or download
```

To leave out one feature and keep the rest, take it out of the full set:

```swift
features: Set(AIChat.Feature.allCases).subtracting([.banners])
```

**`fontFamily`** — the font the chat draws in. Left `nil`, the chat uses the font set for the chatbot
in the Diverge dashboard. Pass the family name of a font your app has registered to draw the chat in
your app's own font instead; the dashboard's font is then not downloaded. Sizes and Dynamic Type stay
as they are, and a name the system does not know draws in the system font.

```swift
fontFamily: "Avenir Next"
```

**`conversationFlow`** — how arriving turns are laid out.

| | |
|--|--|
| `.topDown` (default) | On send, the user's message lifts to the top of the screen and the reply streams into the space reserved beneath it. |
| `.bottomUp` | Classic chat: new turns land at the bottom and the list follows the newest message. |

**`environment`** — which Diverge backend the SDK talks to. Defaults to `.production`; a host that
says nothing keeps talking to the live API. Use `.development` to integrate against backend changes
before they are released. The SDK owns the URLs for both.

```swift
environment: .development
```

## Session tokens

Your backend mints visitor tokens with your Diverge API key; the SDK asks for them through
`tokenProvider` and `resetConversation`. A token lasts 7 days from when it was issued, and its `exp`
claim says when it expires.

- **`tokenProvider`** runs when a chat has no token: at its first request (each `AIChat` asks
  once), after a successful `deleteData`, after a `resetConversation` that threw, after
  `invalidateSession()`, and after a conversation or configuration request is rejected with 401. Until the visitor's token expires,
  return it, so the chat continues the visitor's conversation. Once it has expired, exchange it
  with [`POST /api/v1/chat/auth/reset`][auth-reset], which keeps the visitor and starts a new
  conversation; when there is none, or `/auth/reset` answers 401 (more than 30 days past expiry,
  or after the visitor's data was deleted), mint a new visitor with
  [`POST /api/v1/chat/auth`][auth]. Store the new token as the visitor's current one before
  returning it.
- **`resetConversation`** runs when the visitor starts a new conversation. Exchange the current
  token with `/auth/reset`, which keeps the visitor and starts an empty conversation, or mint a new
  visitor with `/auth` when there is none or the exchange answers 401; store the new token as the
  visitor's current one and return it.
- **`deleteData`** runs when the visitor deletes their data. Delete the data of the visitor whose
  token you hold with [`DELETE /api/v1/chat`][delete] and that token as the bearer; if that answers 401,
  exchange the token with `/auth/reset` and try once more with the new one. Once the deletion
  succeeds, forget the stored token before returning: the API no longer accepts it, so the next
  `tokenProvider` call mints a new visitor. If there is no stored token because this hook or a
  `visitor.data.deleted` event already removed it, the data is deleted: return. Throw in every
  other case, so the visitor is not told their data was deleted when your backend cannot confirm
  it.

A token the API refuses keeps the chat's requests failing until `tokenProvider` returns one the API
accepts. When the visitor's data is deleted elsewhere, the API sends a signed `visitor.data.deleted`
webhook if webhook delivery is configured for the chatbot in that environment: once its signature
checks out, forget the stored token whose `sub` claim is the event's `visitor.id`. Without webhook
delivery, a refused token stays until it expires. `DELETE /api/v1/chat` deletes only the visitor
whose token it is given. A visitor you replaced with a new one because `/auth/reset` refused its
token (more than 30 days past expiry) keeps its conversations, which no API call can delete
afterwards. Every `/auth/reset` starts a new conversation: called on every `tokenProvider` call, it
starts one each time a chat asks for a token, usually each time it opens, and the visitor never sees
their earlier messages.

When the visitor logs in or out, call `invalidateSession()` once `tokenProvider` returns the new
visitor's token. The chat drops its token and everything it remembers about the visitor who left,
metadata still waiting to be sent included, and a chat on screen starts again for the new visitor. An
app that uses the shared configuration can call it on any instance:

```swift
AIChat().invalidateSession()
```

Nothing is reset or closed on the backend, so a visitor who logs back in finds their conversation,
and an open livechat session, as they left it.

[auth]: https://docs.askdiverge.ai/api#chatbot-api/tag/visitor-auth/POST/api/v1/chat/auth
[auth-reset]: https://docs.askdiverge.ai/api#chatbot-api/tag/visitor-auth/POST/api/v1/chat/auth/reset
[delete]: https://docs.askdiverge.ai/api#chatbot-api/tag/visitor-privacy/DELETE/api/v1/chat

## Session metadata

Attach what your CS systems need to identify the visitor, the same way the web widget's
`setMetadata` and `setSignedMetadata` do. Call them at any time, before the chat is shown too; they
are sent in order while a chat of that `AIChat` is on screen with a session, and wait for the next
chat shown otherwise.

```swift
chat.setMetadata([
    "storeSlug": "demo-store",
    "languageCode": "sv",
    "platformName": "ios",
    "screen": .string(currentScreen.id)
])
```

Repeated calls deep-merge into the session's metadata. It comes from the device, so treat it as
untrusted. For trusted values, have your backend sign an RS256 JWT (`iat` and `exp` at most 15
minutes apart) with the key you registered for the chatbot, and pass it on:

```swift
chat.setSignedMetadata(try await myAuth.signedChatMetadata())
```

Its claims are verified and stored as verified metadata, and actions use them only while the newest
token is unexpired. A token has to be unexpired when it reaches the backend, and it is sent only
while a chat is on screen, so sign one on login, again as you present the chat, and on a timer
shorter than its lifetime while the chat is open. Of the tokens set while no chat is shown, the
newest one is sent. A token the backend refuses is dropped. After `deleteData` or
`invalidateSession()`, anything not yet sent is dropped too, so set the new visitor's metadata after
the call.

## Shared and per-instance configuration

The two are not exclusive. Register a shared configuration once at launch and mint instances from it
anywhere:

```swift
AIChat.configure(.init(tokenProvider: …, resetConversation: …, deleteData: …))
let chat = AIChat()
```

A shared configuration suits a single app-wide chat. Passing a configuration directly suits chats
scoped to one screen, where the context or link routing differs per entry point. Both can coexist in
the same app.

## Versioning

Root [`VERSION`](VERSION). After changing it:

```bash
./scripts/sync-version.sh
./scripts/check-version.sh
```

Push a SemVer tag (`v1.0.0`) for a GitHub Release / SPM version. Patch for fixes (`1.0.1`), minor for additive features (`1.1.0`), major for a breaking public-API or wire-contract change (`2.0.0`). The SDK sends its version to the backend on every call, so the tag and `VERSION` must agree.

## License

[Apache-2.0](LICENSE.md) — Copyright © 2026 Diverge
