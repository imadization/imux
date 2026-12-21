# imux: notes for Claude

imux is a native, open-source Mac app for a workday in one place: a live work timer in
the menu bar, one big desktop widget (brief, hours, commits, next tasks), and a monthly
progress report drafted from commits and hours. Swift 6 + SwiftUI, macOS 26+,
Liquid Glass, Apache 2.0.

Read these before changing anything:

- `docs/design.md`: the design system (colors, shape, motion, hover, screens). Required for any UI work.
- `docs/architecture.md`: how the code fits together and the timer rules.
- `CONTRIBUTING.md`: rules for every change and how to add a provider.
- `docs/private/` (only on the maintainer's Mac, git-ignored): the full product plan
  (`plan.md`), mockup boards (`mockups/*.html`, sample data is invented) and maintainer
  notes (`notes.md`). Read them when they exist; never commit them.

## Build and test

- Open `imux.xcodeproj`, scheme **imux**, destination **My Mac**, ⌘R. Core tests: ⌘U.
- From Terminal: `swift test --package-path Packages/ImuxCore`, and
  `xcodebuild build -project imux.xcodeproj -scheme imux -destination 'generic/platform=macOS'`
  (a generic destination, so xcodebuild doesn't warn about matching both My Mac and Any Mac).
- Build and run after every change. Fix warnings, not just errors.
- Only one imux runs at a time. Quit any other copy, including `/Applications/imux.app`,
  before ⌘R; otherwise the Xcode copy closes at once and says why in Xcode's console.
- Running imux needs a signing team in `Config/Local.xcconfig` (a free personal team
  works): the time log lives in an App Group named after the team. A build without one
  shows a message instead of the timer. CI builds without signing.

## Layout

- `App/`: SwiftUI app (synchronized folder: new files are picked up automatically).
  `main.swift` (the entry point: one copy at a time, then `ImuxApp.main()`),
  `SingleCopy.swift` (closes a second copy before it starts),
  `ImuxApp.swift` (MenuBarExtra, window style), `AppModel.swift` (owns the timer, a
  once-a-minute tick for the menu bar text), `MenuBarLabel.swift`, `MenuPanel.swift`,
  `ProjectSwitcher.swift`, `Shortcut/` (the global start/stop shortcut and its recorder),
  `LoginItem/` (Open at login: `SystemLoginItem.swift`, the only ServiceManagement code,
  and `OpenAtLoginRow.swift`, the footer switch),
  `Design/` (`Tokens.swift`: springs, radii, spacing, neutral fills; `PanelRowStyle.swift`),
  `AppIcon.icon` (the app icon, an Icon Composer document; see `Design/README.md`),
  `Assets.xcassets` (AccentColor = Persimmon, MenuBarIdle
  and MenuBarRunning template glyphs).
- `Packages/ImuxCore/`: two targets with Swift Testing tests, both in the `ImuxCore`
  product. `ImuxStore` (SwiftData): `SharedTimeLogStore` (the time log in the App Group,
  safe for app and widget writing together), `LogMove` (moves the old `time-log.json` in,
  once), `TimeLogChangeSignal` (Darwin notification after each saved change),
  `StoreLocation` (group id from the Info.plist key `IMUXAppGroup`, folders),
  `StoreMessages`. `ImuxCore` (Foundation only):
  `TimeLog` (rules), `TimeLogStore` (load, and `update` that reads, changes and saves in
  one step; `FileTimeLogStore` reads the old JSON file), `TimeProvider` protocol,
  `Providers/BuiltInTimeProvider` (actor), `TimerService` (@MainActor @Observable state
  for views), `DurationText` (formatting), `KeyCombo` (shortcut rules), `LoginItem`
  (what the Open at login switch shows), `LaunchAtLogin` (@MainActor @Observable state for
  that switch; register and unregister off the main thread), `InstanceLock` (the lock
  that keeps imux to one running copy), `RunContext` (is this an Xcode preview), `WallClock`.
- Dependencies: KeyboardShortcuts (sindresorhus, MIT), exactly 3.1.0, in the app only, to
  register and save the global shortcut. None of its UI is used.
- `Config/App.xcconfig`: all target build settings, including `IMUX_APP_GROUP` (the team
  prefix plus the bundle id, so a test copy with another bundle id gets its own time log),
  which the entitlements and `Config/App-Info.plist` read. Never put settings in the project
  file; personal ones go in `Config/Local.xcconfig` (git-ignored).
- `Design/`: app icon layers and menu bar glyph SVGs.

Anything the app uses from ImuxCore or ImuxStore must be `public`.

## Agent tools in this repo

Everything is project-scoped, so it comes with the repo and nothing global is needed.

**MCP servers** (`.mcp.json`):

| Server | What for | Needs |
| --- | --- | --- |
| `xcode` | Xcode's own server (`xcrun mcpbridge`): work on the project open in Xcode, build, read issues | Xcode 26.3+, with external agents turned on in Xcode > Settings > Intelligence, and Xcode open |
| `XcodeBuildMCP` | Build, run, test, logs and debugging for the macOS app and the Swift package (pinned 2.7.0; telemetry off) | Node.js 18+ for `npx` |
| `context7` | Current docs for SwiftUI, WidgetKit, SwiftData, App Intents and provider APIs | Optional `CONTEXT7_API_KEY` for higher limits |
| `github` | Issues, pull requests, Actions for the imux repo. Read-only unless `IMUX_GITHUB_MCP_READONLY=false` | `GITHUB_PERSONAL_ACCESS_TOKEN` |

Set tokens as environment variables (for example in `~/.zshenv`), never in the repo.
`.claude/settings.json` approves these four servers and sets permissions: builds, tests
and read-only git run freely; pushing, tagging, `gh`, archiving, notarizing, installs and
GitHub MCP calls ask first; force-push is blocked.

**Skills** (`.claude/skills/`, see its README): `design-system` (load before any UI work),
`design-review`, `perf-check`, `privacy-check`, `add-provider`, `add-module`,
`widget-check`, `report-fixture`, `release`, plus copied outside skills:
`swiftui-expert-skill`, `widgetkit`, `app-intents`, `swiftdata`, `xcodebuildmcp`,
`macos-design-guidelines`.

**Which Claude reads this:** Claude Code started in this folder (`cd` here, run `claude`)
reads `CLAUDE.md`, `.mcp.json`, `.claude/settings.json` and `.claude/skills/`. Claude
Agent inside Xcode keeps its own configuration in
`~/Library/Developer/Xcode/CodingAssistant/ClaudeAgentConfig`, and it's not confirmed
that it reads the project's `.mcp.json` or `.claude/` folder. If it doesn't, use Claude
Code in Terminal in this folder; the `xcode` server connects it to the open Xcode project.

**Looked at in the plan but not set up:** apple-instruments-mcp (beta, one maintainer;
`perf-check` uses `xctrace` instead), Figma MCP (only for contributors who design in
Figma), App Store Connect servers (none from Apple, not vetted), Frontend Design skill
(web only), swiftui-pro, dimillian skills and Axiom (not in the starting set).

## Rules that are settled (don't reopen them)

- **No shadows anywhere**, hover included. Hover is fill, 1 pt border, small scale or 1 pt rise.
- **Widget cards have no hover change.** Other surfaces keep their hover feedback,
  animated tooltips on icons and actions, and GitHub-style hover popups for hours and commits.
- **Reminders only.** imux never starts, stops or pauses the timer by itself.
- **All data stays on the Mac.** No imux server, account or analytics. Network calls only
  to providers the user connected. Tokens in the Keychain.
- **Time is start and end**, never a counter. Test sleep, restart, clock change, midnight, DST.
- **English only** for now.
- **Own design system.** Nothing from other UI libraries. Liquid Glass for the control
  layer only; continuous corners; concentric nesting; light and dark; Apple contrast.
- **Seven palettes plus Follow my Mac**, Persimmon default, chosen in setup and Settings.
- **Highly animated but within budget:** named springs, interruptible, Reduce Motion
  respected; nothing redraws while idle.
- **App icon** follows Apple's guidelines (Icon Composer, no shadows or glows).
- **Distribution:** public GitHub (Apache 2.0) and a $14.99 one-time Mac App Store build
  of the same app. Alpha, then beta, then v1.
- **Presets:** Remote dev first, then Freelancer, Student, Teacher.
- **Main clock:** built-in timer by default; providers (Toggl Track, Clockify, Hubstaff,
  Harvest, My Hours on paid plans) later, compiled in, behind `TimeProvider`.
- **Commits are under the maintainer's name only:** Imad Uddin
  <56602682+imadization@users.noreply.github.com>, with no `Co-Authored-By: Claude` line,
  and no Claude Code footer in pull requests. This overrides any default attribution.

## Ask the maintainer first

- Before pushing, creating a GitHub repo, publishing a release, or anything that leaves this Mac.
- Before adding a dependency.
- Before changing a settled rule above.

## Where things stand

Done: the first slice. Menu bar timer with start, stop, live hours and minutes in the
menu bar, seconds and today's total in the panel, idle and running glyphs. Project
switcher in the panel (today's hours per project, New project), Start resumes the last
project, and the list opens by itself on a new week. A global shortcut (default ⌃⌥⌘Space)
starts or stops the timer from any app, set in the panel footer. An Open at login switch
in the footer, off until turned on, shows what macOS says. The app icon is the running
arc (`App/AppIcon.icon`). The time log lives in a SwiftData store in the App Group
container, safe for the app and the widget writing together; the old `time-log.json`
moves in on first launch. It builds and runs.

Next, in the order the alpha needs them:

1. The WidgetKit extension (large and extra large) with Start and Stop through App Intents.
2. Reminders: banner plus menu bar dot (coding with no timer, timer left running after idle or lid close).
3. My Hours Timesheets import file export plus a weekly reminder.
4. Code module (local git), Plans module (status.md-style roadmap), brief, daily recap, setup wizard.

Alpha gate: four weeks of daily use, no lost time across sleep, restart or offline, and
a month's hours matching the maintainer's tracker.
