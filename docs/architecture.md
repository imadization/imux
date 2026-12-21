# Architecture

imux is a SwiftUI app plus one Swift package of shared code with two targets: ImuxCore
(Foundation only) and ImuxStore (the shared SwiftData store). More targets join later: a
WidgetKit extension and an App Intents layer that the app, the widget and Shortcuts all call.

```
App (SwiftUI, menu bar)          later: Widget extension, App Intents
        │                                   │
        └──────── ImuxCore + ImuxStore ─────┘
                 TimerService (state for views)
                 TimeProvider  ← BuiltInTimeProvider (default)
                                ← Toggl, Clockify, … (later)
                 TimeLog       (rules: start, stop, totals)
                 TimeLogStore  ← SharedTimeLogStore (ImuxStore: SwiftData, App Group)
                               ← FileTimeLogStore (the old JSON file, read once by the move)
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

The built-in timer keeps its log in a SwiftData store in the App Group container
(`<team id>.app.imux.mac`, under `Library/Application Support/imux/`), so the app and the
widget read and write the same data. The group is the team id plus the app's bundle id, so a
copy built with another bundle id, such as `app.imux.mac.perfcheck`, gets a group and a time
log of its own. The store lives in ImuxStore; ImuxCore stays Foundation-only.

- **Every change is one step.** `TimeLogStore.update` takes a short `flock` on
  `time-log.lock` that every writer takes, reads the log fresh, applies one `TimeLog` rule
  and saves only the difference, in one transaction. Two processes can't both start a timer,
  and neither writes over the other. A change that throws, or a save that fails, saves nothing.
- **Reads are cheap.** Every saved change increments a generation number. A read that finds
  the number unchanged returns the copy it already has. A read is a few separate fetches, so
  if the number moved while they ran, another process saved in between, and the read starts
  again under the write lock.
- **Each process hears the other.** After a saved change the writer posts the Darwin
  notification `<group>.time-log-changed`, and the app refreshes the timer when it hears it.
  Nothing polls.
- **Only the app sets the store up.** The widget can't open a store that isn't there, and
  can't read or write one the app hasn't made ready.
- **Signing.** macOS trusts the group because its name starts with the id of the team that
  signed imux, so a build needs a team; a free personal one works (see
  `Config/Local.xcconfig.example`). A build without one says so, rather than put the log
  where signed builds never look.

### Moving the old log

Before the shared store, the log was `time-log.json` in the app's own container. The first
launch of a newer imux moves it, once, holding the write lock throughout. It waits while
macOS lists another copy of imux: a copy from before the instance lock takes no lock, keeps
its own copy of the log, and would write it back over the stub. Then:

1. Back the file up byte for byte as `time-log-v1-backup.json`, flushed to disk. A backup is
   never overwritten: if a different one is there, the next is `-2`, then `-3`.
2. Import it into the store, which isn't ready yet.
3. Check that the store holds exactly the file's log: every project and entry, every field,
   in order. If not, wipe the store and say so; the file is untouched.
4. Flush the store to disk, then replace `time-log.json` with a small stub marked version 2,
   also flushed.
5. Mark the store ready.

A crash before step 4 means the next launch starts over with the same file and backup; a
crash after it means the next launch only marks the store ready. A file that can't be read,
one from a newer imux, or a folder imux isn't allowed to look into stops the move with
nothing changed; only "no such file" counts as a new install. A stub with no store says the
store is missing and points to the backup; imux never starts an empty log in its place. imux
from before the move reads only version 1, so for the stub it shows "saved by a newer imux"
and never writes over it.

If someone deletes the stub and runs an older imux, that copy starts a new `time-log.json`.
imux leaves that file alone and keeps using the store, so the time in that file isn't shown.

Joining the paid developer program later changes the team id, and with it the group's
name. That will need a second move, which isn't built yet.

## One copy at a time

Copies of imux with one bundle id, such as an Xcode build and the one in /Applications,
share one time log, and two running at once would mean two menu bar items and two
listeners for one shortcut. So only one runs: `main.swift` takes the core's `InstanceLock`
(a `flock`) before the app starts. There are two lock files:
- `imux.lock` in the app's own container, where the log lived before the shared store.
  Copies from before the store only know this one, so it's taken first, and none of them
  can run beside a newer copy.
- `imux.lock` next to the shared store.

The first copy keeps both. A later one writes "imux is already running from <path>. Quit
that copy first; this one has closed." to standard error (Xcode's console shows it) and
exits before it opens the store. The running copy is never disturbed, and nothing shows a
window.

The kernel releases the locks when imux quits or crashes, and decides between two copies
that start at the same moment. Xcode previews skip them, and imux still starts if a lock
can't be made. Copies with another bundle id, such as `app.imux.mac.perfcheck`, have their
own container, group, locks and time log. The widget takes neither lock: the store itself is safe for
several writers (see Storage).

Xcode previews may start the app itself, so `AppModel()` checks `RunContext.isPreview`
first. A preview gets an empty log in memory and never opens the store, moves the log,
hears the signal or registers the shortcut.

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
