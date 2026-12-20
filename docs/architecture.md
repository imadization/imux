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

## Performance

The menu bar text shows hours and minutes, so the app wakes once a minute while the
timer runs and not at all while it is stopped. Seconds in the panel use SwiftUI's
self-updating timer text, which redraws only those digits.
