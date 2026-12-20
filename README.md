# imux

A native Mac app that keeps your workday in one place: a live work timer in the
menu bar, one big desktop widget with your hours, commits and next tasks, and a
monthly progress report that writes itself as you work.

> **Status: early alpha.** What works today is the menu bar timer: start, stop,
> and live time in the menu bar. The widget, projects, reminders and providers are next.

## Privacy

Everything imux stores stays on your Mac. imux has no account, no server and no
analytics. It only talks to a service when you connect that service yourself, and
then it talks to it straight from your Mac.

## What works now

- **Menu bar timer:** click the imux icon, then Start or Stop. Return works too.
- **Live time:** while the timer runs, the menu bar shows hours and minutes, like `2:14`.
  The panel shows seconds and today's total.
- **Safe time:** imux saves when you started and stopped, never a running counter,
  so time survives sleep, restarts, crashes and clock changes.

## Requirements

- macOS 26 Tahoe or later
- Xcode 26 or later to build

## Build and run

1. Clone the repo and open `imux.xcodeproj` in Xcode.
2. Pick the **imux** scheme and **My Mac** as the destination.
3. Press **Run** (⌘R). The imux icon appears in the menu bar; there is no Dock icon.

The app is set to **Sign to Run Locally**, so you don't need an Apple developer
account to run it. To sign with your own team, copy `Config/Local.xcconfig.example`
to `Config/Local.xcconfig` and set `DEVELOPMENT_TEAM`.

Run the core tests with ⌘U in Xcode, or from Terminal:

```sh
swift test --package-path Packages/ImuxCore
```

## How it's built

- `App/`: the SwiftUI app: menu bar label, menu bar panel and app state.
- `Packages/ImuxCore/`: the timer model, storage and provider protocols. No UI code,
  only Foundation, fully unit-tested.
- `Config/`: build settings and entitlements. The app runs in the App Sandbox.
- `Design/`: icon layers and menu bar glyphs.
- `docs/`: architecture notes.

See [docs/architecture.md](docs/architecture.md) for how the parts fit together.

## Contributing

Contributions are welcome. Read [CONTRIBUTING.md](CONTRIBUTING.md) first; it covers
the design rules and how to add a time provider.

## License

The code is licensed under the [Apache License 2.0](LICENSE).

## Name and icon

The imux name and app icon belong to the project's maintainer and are not covered by
the Apache License. If you publish your own build or fork, please give it another
name and icon.
