---
name: design-review
description: Review imux UI changes against the design system and motion checklist. Use before calling any UI change done, or when asked to review a screen.
---

# Design review

Review the changed views against `docs/design.md` and report each failure with file and line.

## Checklist

- [ ] No `.shadow(` anywhere in the diff (`git diff | grep -n '\.shadow('` must be empty).
- [ ] Hover uses fill, border, scale or 1 pt rise only. Widget cards have no hover change.
- [ ] Glass only on the control layer; no glass inside glass; only Start and Stop tinted.
- [ ] Corners are continuous; nested radii are concentric.
- [ ] Every number that changes uses tabular figures; timers and hours use `.contentTransition(.numericText())`.
- [ ] Colors come from tokens or system semantic colors; both light and dark checked.
- [ ] Accent never used for small text on glass; text contrast at least 4.5:1.
- [ ] Every animation uses a named spring and has a Reduce Motion fallback.
- [ ] Interrupt test: fast double clicks and quick open-close cause no jumps.
- [ ] Icon-only controls and actions have tooltips and VoiceOver labels.
- [ ] Keyboard: the change works without a mouse.
- [ ] Nothing redraws while idle (only the running timer text updates each second).
- [ ] Checked on a real desktop with a busy wallpaper behind the glass.

Build and run the app (or open SwiftUI previews) in light and dark before you sign off.
Say which items you could not check and why.
