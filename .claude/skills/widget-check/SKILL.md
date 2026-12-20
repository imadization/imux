---
name: widget-check
description: Check the imux desktop widget in every rendering mode and size. Use after any change to the widget extension. (The widget is not built yet.)
---

# Widget check

The WidgetKit extension doesn't exist yet. When it does:

1. Build the widget scheme for macOS.
2. Render previews of each size (large, extra large) in full color, accented (tinted)
   and clear modes, light and dark. Use `#Preview(as: .systemExtraLarge)` timelines with
   a running and a stopped entry.
3. Check: text never truncates or overflows; the layout reads in plain white (accented
   mode); the timer uses self-updating text; the only control is Start or Stop through an
   App Intent; widget cards have no hover change.
4. Check animations: only on content change, under 2 seconds, nothing loops.
5. Check the timeline reloads only after a data change or button press.

Report each problem with the size and mode where it shows.
