# Contributing to imux

Thanks for helping. This guide covers setup, the rules every change follows, and
how to add a time provider.

## Setup

1. Install Xcode 26 or later on macOS 26 or later.
2. Open `imux.xcodeproj` and run the **imux** scheme.
3. Personal settings, such as your signing team, go in `Config/Local.xcconfig`
   (copy `Config/Local.xcconfig.example`). It is git-ignored, so the project file
   stays clean. imux needs a team to run: the time log lives in an App Group named
   after it. A free personal team works (add your Apple ID in Xcode > Settings > Accounts).

## Layout

| Path | What lives there |
| --- | --- |
| `App/` | SwiftUI views and app state. Files here are picked up by Xcode automatically. |
| `Packages/ImuxCore/` | Timer model and providers (ImuxCore, Foundation only) and the shared store (ImuxStore, SwiftData). No SwiftUI, no AppKit. |
| `Config/` | Build settings and entitlements. |
| `Design/` | Icon layers and menu bar glyphs. |
| `docs/` | Architecture notes. |

## Rules for every change

- **Tests:** logic goes in `ImuxCore` with Swift Testing tests. Run
  `swift test --package-path Packages/ImuxCore` before you open a pull request.
- **Time is start and end.** Never store a running counter. Add a test for any case
  that touches sleep, restarts, clock changes, midnight or daylight saving.
- **No automatic timer changes.** imux reminds; it never starts or stops time by itself.
- **Data stays local.** No analytics, no imux server. Network calls go only to a
  provider the user turned on.
- **Design:** native controls and Liquid Glass for the control layer only. No
  shadows anywhere, hover included: use fill, border or scale instead. Tabular
  figures for numbers. Light and dark mode.
- **Accessibility:** every control has a VoiceOver label, everything works from
  the keyboard, and animations respect Reduce Motion.
- **Performance:** nothing redraws while idle. Only the timer text updates each second.
- **Dependencies:** as few as possible, with pinned versions. Ask in an issue first.

## Adding a time provider

A provider connects imux to a time tracker such as Toggl Track or Clockify.

1. Add a type in `Packages/ImuxCore/Sources/ImuxCore/Providers/` that conforms to
   `TimeProvider`. Give it a stable `static let id`.
2. Keep tokens in the Keychain, never in files or logs. Use PKCE for OAuth sign-ins.
3. Respect the service's rate limits; poll at most once a minute.
4. Add tests with the network mocked. Tests must not call the real service.
5. Note in your pull request what the service's API can and can't do (for example,
   whether it can start a running timer).

Providers are compiled into imux; there is no runtime plugin loading.

## Pull requests

- Keep each pull request to one change, with a short description of what a user sees
  before and after.
- Write commit messages in the imperative: "Add Clockify provider".
- CI builds the app and runs the core tests on every pull request.

By contributing, you agree that your contribution is licensed under the Apache
License 2.0, as section 5 of the license describes.

## Conduct

Everyone taking part follows the [Code of Conduct](CODE_OF_CONDUCT.md).
