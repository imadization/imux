---
name: add-provider
description: Add a time provider (Toggl Track, Clockify, Hubstaff, Harvest, My Hours or another tracker) to imux. Use when asked to connect imux to a time tracking service.
---

# Add a time provider

A provider connects imux's main clock to a tracking service through `TimeProvider`
(`Packages/ImuxCore/Sources/ImuxCore/TimeProvider.swift`).

1. **Check the API first** with Context7 or the service's docs: auth (token or OAuth with
   PKCE), whether it can start and stop a running timer, rate limits, and which plans
   include API access. Write what you found at the top of the provider file.
2. **Create** `Packages/ImuxCore/Sources/ImuxCore/Providers/<Name>TimeProvider.swift`:
   an `actor` conforming to `TimeProvider`, with a stable `static let id` (lowercase,
   never changed after release) and a `displayName`.
3. **Network** through an injected protocol (for example `HTTPClient`) so tests can mock it.
   Poll at most once a minute. Respect the service's limits.
4. **Secrets** in the Keychain only. Never log tokens or responses that contain personal data.
5. **If the service can't start a timer**, keep imux's built-in timer as the clock and
   write finished entries to the service.
6. **Tests** in `Packages/ImuxCore/Tests/ImuxCoreTests/<Name>TimeProviderTests.swift` with
   Swift Testing and a mocked network: start, stop, entries in a range, auth failure,
   rate limit, offline.
7. **Docs:** add the provider to README and note its API limits in the PR.
8. Run `swift test --package-path Packages/ImuxCore`, then the `privacy-check` skill.

Never call the real service from tests, and never commit a token.
