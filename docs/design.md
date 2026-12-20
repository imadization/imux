# imux design system

The visual and motion rules for every imux screen. Values come from the mockups
made before any code; Swift tokens should match them. When this file and a mockup
disagree, this file wins, and the difference should be fixed.

## Principles

- **Native first.** Apple's Human Interface Guidelines for macOS, SF Pro, SF Symbols,
  system controls and spacing. Custom styling only where it earns its place.
- **Light and dark** follow the Mac's appearance. Every color has both.
- **One accent, used on purpose.** It tints Start and Stop, the running timer and the
  heatmap. Nothing else is colored.
- **Numbers lead.** Tabular figures (`.monospacedDigit()`) for every timer and hour.
- **Calm, physical motion.** Springs, interruptible, tied to a change the user caused.
- **Density by surface.** Widget: a glance. Menu bar: quick to use. App window: detail.
- **Our own design system.** Take nothing from other UI libraries.

## No shadows

No drop shadows anywhere: not under windows, glass, cards, buttons, tooltips or
popups, and no glow under Start and Stop. Hover is never a shadow.

Hover feedback is one of: a light fill, a 1 pt border, a small scale, or a 1 pt rise.
Hairline edges (0.5 pt), focus rings and selection rings are outlines and stay.

**Widget cards get no hover change.** Desktop widgets don't react to the pointer;
a click on a widget area opens the app at that section. Only the widget's Start or
Stop button has a tooltip. Everything else keeps its hover feedback.

## Liquid Glass

- Glass for the control layer only: the menu bar panel, the app's inset sidebar,
  alerts and the tab lens. Lists, recap and report content sit on plain fills.
- No glass on glass. Things placed on glass use fills and vibrancy.
- Regular glass by default. Clear glass only in the widget's clear mode, dimmed where
  text sits over a bright desktop.
- Tint only the primary action (Start and Stop): `.buttonStyle(.glassProminent)`.
- Interrupting alerts sit over a dimming layer.
- Glass appears from the control that opened it, with scale and blur, not a fade.
- Glass in the mockups is 78% opaque so secondary text keeps 4.5:1 over any wallpaper.

## Shape

- Continuous squircle corners everywhere: `RoundedRectangle(cornerRadius:style: .continuous)`.
- Concentric nesting: inner radius = outer radius - padding.

| Surface | Radius | Padding | Inner radius |
| --- | --- | --- | --- |
| Widget | 34 | 16 | Cards 18 |
| App window | 26 | 8 | Sidebar 18, rows 10 |
| Menu bar panel | System | 16 | Cards 14, rows 10 |

- Large controls are capsules. Mini, small and medium controls are rounded rectangles.

## Color

### Accent palettes

The user picks one in setup (Look step) and in Settings, Appearance, with a live preview
on hover. Persimmon is the default. "Follow my Mac" uses the system accent; where it falls
below 4.5:1 on a surface, use it for fills and icons only and set text in ink.

| Palette | Accent light | Text on accent light | Accent dark | Text on accent dark |
| --- | --- | --- | --- | --- |
| Persimmon (default) | #C2431B | #FFFFFF | #FF7C4D | #1E0D06 |
| Saffron | #9A6100 | #FFFFFF | #F5B83D | #2A1A00 |
| Moss | #4E7A2A | #FFFFFF | #A8D26B | #13210A |
| Tide | #0B7A76 | #FFFFFF | #46D3C6 | #05211F |
| Glacier | #1F5FD6 | #FFFFFF | #7FB0FF | #081733 |
| Plum | #8E3A73 | #FFFFFF | #E38CC4 | #2A0B20 |
| Graphite | #1C1C1E | #FFFFFF | #F2F2F2 | #111113 |
| Follow my Mac | system | | system | |

Every pair above meets 4.5:1 for button text and on the widget surface
(about #F7F5F2 light, #222227 dark). Never use the accent for small text on glass;
use secondary ink with an accent dot instead.

Mockup wallpaper tones per palette (for previews and the setup wizard only), light
`w0 to w4` then dark:

| Palette | Light | Dark |
| --- | --- | --- |
| Persimmon | #F2DCCB #EAC0A2 #DC9874 #BC6C4F #7C4434 | #1A1210 #2B1B15 #3D241B #24150F #0E0806 |
| Saffron | #F6E9CC #EED6A2 #DDB86E #B98C40 #6E4E1E | #17130A #2A2210 #3B2F14 #221A0B #0D0A04 |
| Moss | #E7EBDC #CFD9B6 #A9BF84 #7E9758 #3F5129 | #0F140C #1A2414 #25331C #18211A #080B06 |
| Tide | #DDEEEB #B7DDD7 #86C3BB #4F9A93 #1F5753 | #0A1617 #112426 #173336 #0E1E20 #040B0C |
| Glacier | #E4EBF6 #C6D5EE #9DB6E0 #6C88C2 #2F4475 | #0B1020 #121A33 #1A2547 #111830 #05070F |
| Plum | #F2E3EB #E3C3D5 #CC97B5 #A06587 #5A2C4A | #170D14 #261521 #361D2F #20111C #0A0509 |
| Graphite | #EBEAE8 #D5D3CF #B9B6B0 #8F8B84 #4A4744 | #111112 #1B1B1D #262628 #18181A #080809 |

### Neutrals

| Token | Light | Dark |
| --- | --- | --- |
| ink (primary text) | #17181B | #F3F1EE |
| ink2 (secondary text) | ink at 76% | ink at 80% |
| ink3 (tertiary text) | ink at 68% | ink at 70% |
| fill | #17181B at 5% | white at 6% |
| fill2 (pressed, selected) | #17181B at 9% | white at 11% |
| line (hairlines) | #17181B at 10% | white at 11% |
| glass (mockup stand-in) | white at 78% | #24242C at 78% |
| switchOn (a switch that's on) | system grey | system grey |
| warning | | #F2A94B |

Prefer system semantic colors (`.primary`, `.secondary`, `.separator`) in SwiftUI where
they match; use these tokens where the mockups need something specific. Switches are
tinted `switchOn`, close to the Mac's Graphite accent, so the accent stays on Start and
Stop. Not ink: in dark mode it's near white under the switch's white knob.

### Increase Contrast and Reduce Transparency

Increase Contrast: secondary text becomes full ink, lines get stronger, glass becomes
opaque with a solid outline. Reduce Transparency: glass becomes frostier. Follow the
macOS settings; never add an in-app switch for them.

## Type

SF Pro (system font). Timers use the rounded design with tabular figures. Seconds sit
smaller and dimmer than hours and minutes. No custom fonts.

## Motion

Every animation is a spring, can be interrupted, and becomes a short cross-fade under
Reduce Motion (`@Environment(\.accessibilityReduceMotion)`).

| Spring | Use | Mockup timing | SwiftUI starting point |
| --- | --- | --- | --- |
| quick | Presses, toggles, Start and Stop | 380 ms, slight bounce | `.spring(duration: 0.38, bounce: 0.12)` |
| settle | Panels opening, cards | 640 ms, soft overshoot | `.spring(duration: 0.64, bounce: 0.15)` |
| glide | Layout changes, list reflow, tab lens | 740 ms, no bounce | `.spring(duration: 0.74, bounce: 0)` |
| pop | Tooltips, small popups | 560 ms, visible bounce | `.spring(duration: 0.56, bounce: 0.25)` |

Keep these in one token file and tune them on device; don't write one-off values.

- **Rolling numbers:** `.contentTransition(.numericText())` for hours and timers.
- **Start and Stop:** the symbol morphs (`.symbolEffect(.replace)`), the tint carries
  the state, and a press flexes the control.
- **Panels open from where you click** and shrink back into that point.
- **Tab lens:** one glass lens slides between tabs and stretches as it travels.
- **Ticked task:** lifts away; the list closes the gap on `glide`.
- **Widget:** animates only when content changes (new timeline entry or button press),
  finishes within 2 seconds, never loops. Seconds tick plainly; hours roll; the next
  task slides in.

## Tooltips and hover popups

- Every icon-only control and every action has a tooltip, shown after 420 ms with the
  `pop` spring. Dark bubble in light mode, light bubble in dark mode. No shadow.
- Hours and commits get GitHub-style hover popups: hover a heatmap day or an hours bar
  to see that day's hours, commits and merges. One popup slides between cells rather
  than many appearing and disappearing.

## Screens

### Menu bar

- Stopped: the idle glyph alone. Running: the running glyph plus hours and minutes (`2:14`).
  A small dot appears when a reminder waits.
- Glyphs are 18 pt template images in black and clear (`App/Assets.xcassets`).
- Panel (glass): project and switcher, live timer with seconds, Start or Stop, today's
  short recap (hours, commits, merged, mail), any reminder with its buttons, Open imux (⌘O).
- Weekly project pick: until the first start of a week, and when there is more than one
  project, each panel open unfolds the project list (on `settle`) under a "New week" line.
  Start still resumes the last project in one click; the shortcut and widget never ask.
- Shortcut to start or stop from anywhere, set by the user. Default ⌃⌥⌘Space: the mockups'
  ⌃⌥Space is macOS's own "Select next source in Input menu". Until Settings exists, it's
  set in the panel footer: key caps that record a new combo on click (Esc cancels, Delete
  turns it off; while recording, the line under the row says so). A combo needs ⌃, or
  both ⌘ and ⌥, so other apps keep their shortcuts; one macOS already uses saves with a
  one-line warning.
- Open at login: a switch in the panel footer, under the shortcut, until Settings exists
  (then Settings, General). Off until the user turns it on. It shows what macOS says,
  read each time the panel opens, so turning imux off in System Settings shows here.
  When macOS holds it for the user's say in System Settings (which it may also report
  after imux is switched off there), the switch is off and a quiet note says "Off in
  System Settings, Login Items & Extensions." with an Open Login Items button; a flip
  that didn't take says so the same way. Opening at login never starts the timer.

### Desktop widget (extra large; large is a lighter version)

- Top left: project, state, live elapsed time, today's hours, Start or Stop.
- Top right: brief (weather, next meeting, one line on the day).
- Middle: next two or three tasks, then "Merged, not yet ticked".
- Bottom: 8-week heat strip of hours and commits.
- Full color, clear and tinted styles must all read well; layout must work in plain white.

### App window (tabs: Today, Plans, Code, Report; Settings at ⌘,)

- Glass sidebar with the sliding tab lens, an 8-week heat strip, and Settings.
- Header: a persistent timer pill with the only accent button (Start or Stop).
- **Today:** brief, hours today, client clocks, recap (mail, Slack, merged, meetings,
  Claude Code sessions), timer-and-commit flags with buttons (add time or dismiss),
  Ask Claude (copies today's summary; nothing sent in the background).
- **Plans:** sprint from the roadmap file with progress, "merged, not yet ticked"
  (read only, imux never edits the roadmap), sources.
- **Code:** stats, today's commits, pull requests with state chips, 8-week heatmap with popups.
- **Report:** A4-style draft (no client name until export), key numbers, delivered work,
  recheck list, Polish with Claude and Export.

### Setup wizard

Welcome, preset, Look (palette with live preview), main clock, code folders,
plans, brief and clocks, reminders, widget, shortcut and Open at login, done with a
first brief.
Every step can be skipped and changed later in Settings.

### Settings, Appearance

Eight swatches with live preview on hover, "Preview the widget as" full color, clear
or tinted, reset to Persimmon. Accessibility settings follow System Settings.

## App icon

The running arc: a timer dial with a 270-degree arc and a live dot. The icon is
`App/AppIcon.icon`, built from the layers in the root `Design/` folder; see
`Design/README.md`. Edit it in Icon Composer (Xcode > Open Developer Tool) and re-render
every appearance after a change. It must follow Apple's app icon guidelines, with no
shadows, glows or highlights in the layers.
