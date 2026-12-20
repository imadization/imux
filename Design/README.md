# Design sources

## App icon: Running arc

`AppIcon/` holds the layers for Icon Composer. Each is 1024 x 1024, square and unmasked:
macOS adds the corners and the Liquid Glass light. The app's icon is `App/AppIcon.icon`,
built from these layers and checked with Icon Composer's `ictool` in all six macOS
appearances (default, dark, tinted light and dark, clear light and dark).

| File | Layer |
| --- | --- |
| `1-background-default.svg`, `1-background-dark.svg` | Gradient #FCEEDD to #EAC0A2 (dark #3D241B to #0E0806). You can set the same gradient in Icon Composer instead. |
| `2-dial.svg` | White disc, r 312. Opacity 70% default, 14% dark. |
| `3-arc.svg`, `3-arc-dark.svg` | Arc of 270 degrees from 12 o'clock, band 116. Gradient #D16947 to #C2431B (dark #FF8A5F to #D96941). |
| `3-arc-mono.svg` | The arc in white, for the tinted and clear (mono) appearances. |
| `4-dot.svg`, `4-dot-dark.svg` | Live dot at the arc's end, r 32, white (#F3C6A6 in dark). Grouped with the arc. |

In `AppIcon.icon` the background is the gradient fill, and two groups sit on it, both
with their shadow off: "Arc" (the dot over the arc) in front, "Dial" behind. The dial
is 70% opaque, 14% in dark.

Mono: background darkest, dial middle, arc and dot brightest. Icon Composer derives
mono from brightness, which would make the white dial brightest and nearly hide the
persimmon arc, so the mono overrides use `3-arc-mono.svg` at 85% and the dial at 20%.
The files have no shadows, glows or highlights.

## Menu bar

`MenuBar/imux-idle.svg` (ring, dot at the top) and `MenuBar/imux-running.svg`
(faint ring, arc and dot) are 18 pt template images in black and clear. The app uses
copies of them in `App/Assets.xcassets`, set to render as template images.

## Rules

- No shadows: not on cards, buttons or hover. Hover uses fill, border or scale.
- Light and dark, Apple contrast, Reduce Motion and Reduce Transparency respected.
- Persimmon is the default accent (#C2431B light, #FF7C4D dark).
