---
name: perf-check
description: Record and check an Instruments trace of imux against its performance budget. Use after UI or animation changes, before a pull request is ready, or when something feels slow.
---

# Performance check

## Budget

| Area | Budget |
| --- | --- |
| Animation | No hitches in the main transitions |
| View updates | None over 500 µs in normal use; none over 1 ms |
| Update frequency | Only the timer text updates each second; nothing redraws while idle |
| Idle CPU | Near zero; providers polled at most once a minute |
| Launch | Menu bar ready within 1 second of login (proposed) |
| Memory | Under 100 MB (proposed) |

## Steps

1. Build the app in Release: `xcodebuild build -project imux.xcodeproj -scheme imux -configuration Release -destination 'generic/platform=macOS'`.
2. Launch imux, then record with the SwiftUI template on the host Mac. The
   `swiftui-expert-skill` has a recorder:
   `python3 .claude/skills/swiftui-expert-skill/scripts/record_trace.py --attach imux --stop-file /tmp/stop-imux-trace --output /tmp/imux.trace`
3. Walk through: open the menu bar panel, start the timer, wait 70 seconds, stop, close the panel.
4. `touch /tmp/stop-imux-trace` to stop recording.
5. Analyse: `python3 .claude/skills/swiftui-expert-skill/scripts/analyze_trace.py --trace /tmp/imux.trace --json-only --top 10`.
6. Compare with the budget. List what's over, with the view and the cause, and suggest fixes.

Traces stay in `/tmp`; never commit them.
