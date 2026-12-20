---
name: add-module
description: Add a new imux module (Code, Plans, Mail and calendar, Brief, Recap, Report) with its protocol and first provider. Use when starting a new area of the app.
---

# Add a module

A module is an area of imux with one Swift protocol in ImuxCore and one or more providers.
See the modules table in `docs/private/plan.md` (if present) and `docs/architecture.md`.

1. Define the protocol in `Packages/ImuxCore/Sources/ImuxCore/<Module>/<Module>Provider.swift`.
   Keep it small: what the app reads, as async throws functions returning value types.
2. Add the first provider next to it (for example the local git reader for Code, or the
   status.md parser for Plans). Read-only unless the module must write.
3. Value types are `Codable`, `Sendable`, `Hashable`. No UI types in ImuxCore.
4. Tests with fixtures in `Tests/ImuxCoreTests/Fixtures/`. No network in tests.
5. A `@MainActor @Observable` service for the app, like `TimerService`.
6. Respect folder access: only folders the user picked, through security-scoped bookmarks.
7. Update `docs/architecture.md`, then run the tests and the `privacy-check` skill.
