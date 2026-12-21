# Architecture

imux is a SwiftUI app plus one Swift package of shared core code. More targets join
later: a WidgetKit extension and an App Intents layer that the app, the widget and
Shortcuts all call.

```
App (SwiftUI, menu bar)          later: Widget extension, App Intents
        │                                   │
        └──────────── ImuxCore ─────────────┘
                 TimerService (state for views)
                 TimeProvider  ← BuiltInTimeProvider (default)
                                ← Toggl, Clockify, … (later)
                 TimeLog       (rules: start, stop, totals)
                 TimeLogStore  ← FileTimeLogStore (JSON, atomic)
```

## Core rules

- **One main clock.** The user picks a time provider. The built-in timer is the
  default and needs no account. At most one entry runs at a time.
- **Start and end, never a counter.** A `TimeEntry` stores `start` and `end`; a
  running entry has no `end`. Lengths are worked out when shown. If the clock moves
  back, a stop never makes a negative length.
- **Save first.** The built-in provider writes the log before a change counts. If
  the write fails, the change is undone and the app shows a message.
- **Never overwrite what can't be read.** A log file from a newer imux, or one that
  can't be read, is left untouched.
- **Switching projects keeps the clock going.** A switch while the timer runs ends
  the running entry and starts one for the new project at the same moment, so no
  time is lost or counted twice. A switch while stopped only changes the project the
  next start uses. Both are saved, so imux resumes the last project after a restart.
- **Days are calendar days.** Totals use `Calendar.dateInterval(of: .day, …)`, so
  entries split at midnight and daylight saving days have the right length.
- **Reminders, never automatic changes.** imux may remind you; it never starts or
  stops the timer on its own.

## Storage

For now the built-in timer keeps `time-log.json` in Application Support, inside the
app's sandbox container. When the widget arrives, storage moves to the App Group
container so the app and the widget read the same data, behind the same
`TimeLogStore` protocol.

## One copy at a time

Copies of imux with one bundle id, such as an Xcode build and the one in /Applications,
share one sandbox container and one time log. The built-in timer loads the log once and
saves its whole copy on every change, so two copies running at once would overwrite each
other's time. So only one runs: `main.swift` takes the core's `InstanceLock`, a `flock` on
`imux.lock` next to the time log, before the app starts. The first copy keeps it; a later
one writes "imux is already running from <path>. Quit that copy first; this one has
closed." to standard error (Xcode's console shows it) and exits before it reads the log.
The running copy is never disturbed, and nothing shows a window.

The kernel releases the lock when imux quits or crashes, and decides between two copies
that start at the same moment. Xcode previews skip it, and imux still starts if the lock
can't be made. Copies with another bundle id, such as `app.imux.mac.perfcheck`, have their
own container, log and lock. Making the store safe for more than one writer at a time
belongs to the App Group storage, with the widget.

## Login item

Open at login belongs to macOS, which the user can change in System Settings at any
time, so imux saves nothing about it. The core's `LaunchAtLogin` reads the status through
`LoginItemService` at launch, each time the panel opens and after each flip, and
`LoginItemState` decides what the row shows. A read that began before a flip never
writes over the flip's answer. The switch is on only for `.enabled`: macOS reports
`.requiresApproval` while it waits for the user, and possibly after they switch imux off
there; `.notFound` is what a copy reads before it has ever turned this on. Register
and unregister wait on a system process, so they run off the main thread. Only
`SystemLoginItem` talks to ServiceManagement; previews use a fixed stand-in, so
rendering one never changes the Mac's login items.

macOS opens the copy of imux that turned it on, tracked by its path, so the copy used
every day belongs in /Applications: a build in Xcode's DerivedData can be cleaned away.
Another copy with the same bundle id reads off and can't turn the first one off.

## Performance

The menu bar text shows hours and minutes, so the app wakes once a minute while the
timer runs and not at all while it is stopped. Seconds in the panel use SwiftUI's
self-updating timer text, which redraws only those digits.
