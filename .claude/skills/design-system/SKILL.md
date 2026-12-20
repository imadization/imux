---
name: design-system
description: imux's design rules and tokens. Load before creating or changing any SwiftUI view, color, animation, hover state, tooltip, icon or layout in imux.
---

# imux design system

`docs/design.md` is the source of truth. Read the parts that apply before you touch a view.
When this skill and a generic SwiftUI skill disagree, this skill wins.

## Hard rules

- **No shadows anywhere.** No `.shadow`, no glow, no drop shadow on windows, glass, cards,
  buttons, tooltips or popups. Hover is a fill, a 1 pt border, a small scale or a 1 pt rise.
- **Widget cards get no hover change.** Only the widget's Start or Stop button has a tooltip.
- **Liquid Glass only on the control layer** (menu bar panel, sidebar, alerts, tab lens).
  No glass on glass. Only Start and Stop are tinted (`.buttonStyle(.glassProminent)`).
- **Continuous corners** (`style: .continuous`) and **concentric nesting**
  (inner radius = outer radius - padding). Large controls are capsules.
- **One accent**, from the user's palette. Never use the accent for small text on glass.
- **Tabular figures** (`.monospacedDigit()`) for every timer and hour value.
- **Light and dark** for every color; respect Increase Contrast and Reduce Transparency.
- **Motion:** named springs only (quick, settle, glide, pop), interruptible, with a
  cross-fade fallback under Reduce Motion. Nothing loops in the widget.
- **Tooltips** on every icon-only control and action: 420 ms delay, `pop` spring, no shadow.
- **Accessibility:** a VoiceOver label on every control; full keyboard use.

## Tokens

Keep colors, radii and springs in one Swift token file (create `App/Design/Tokens.swift`
when the first token is needed). Values are in `docs/design.md`: palettes (Persimmon
default), neutrals, radii (widget 34/16/18, window 26/8/18/10), springs.

## Before you finish

Run the `design-review` skill on what you changed.
