# Integration guides

Per-release guides for host apps integrating the **iOS** Diverge SDK.

| File | Purpose |
|------|---------|
| [`TEMPLATE.md`](TEMPLATE.md) | Skeleton for a new release guide |
| [`v1.0.0.md`](v1.0.0.md) | First stable release; integration and migration from `0.1.0` |
| [`v0.1.0.md`](v0.1.0.md) | Pre-release baseline; superseded by the `1.0.0` public surface |

## What each release gets from the backend

Every release calls the chatbot API at `/api/v1/`. That version never takes a breaking change: a
breaking change comes with a new API version and a new major SDK. Each release also tells the
backend what it can show, in the `X-Diverge-SDK-Version` and `X-Diverge-Client-Profile` headers,
and the backend keeps customer service (forms, the handover to a person and photo requests) from a
release that can't show it. That rule rolls out together with SDK 1.1.2.

| SDK | API | Client profile | Shows |
|-----|-----|----------------|-------|
| 1.0.x | v1 | `product-recommendation` | Text, tables and product cards |
| 1.1.0, 1.1.1 | v1 | `product-recommendation` | 1.0 plus forms, the handover to a person and livechat, photo requests, images and files |
| 1.1.2 and later | v1 | `product-recommendation, customer-service` | The same as 1.1.0 |

The Android SDK sends `customer-service` from 1.1.0.

## Process (every tagged release)

1. Bump `VERSION`, run `./scripts/sync-version.sh`, update root `CHANGELOG.md`.
2. If there are breaking changes or migration steps, copy `TEMPLATE.md` → `vX.Y.Z.md` and fill it in.
3. Update the GitHub Release body from [`../releases/RELEASE_NOTES_TEMPLATE.md`](../releases/RELEASE_NOTES_TEMPLATE.md).
4. Tag `vX.Y.Z` (or beta/canary) and push — see [`../ops/canary-release.md`](../ops/canary-release.md).
