# Design sources

## App icon: Running arc

`AppIcon/` holds the layers for Icon Composer. Each is 1024 x 1024, square and unmasked:
macOS adds the corners and the Liquid Glass light.

| File | Layer |
| --- | --- |
| `1-background-default.svg`, `1-background-dark.svg` | Gradient #FCEEDD to #EAC0A2 (dark #3D241B to #0E0806). You can set the same gradient in Icon Composer instead. |
| `2-dial.svg` | White disc, r 312. Opacity 70% default, 14% dark. |
| `3-arc.svg`, `3-arc-dark.svg` | Arc of 270 degrees from 12 o'clock, band 116. Gradient #D16947 to #C2431B (dark #FF8A5F to #D96941). |
| `4-dot.svg` | Live dot at the arc's end, r 32, white (#F3C6A6 in dark). Group it with the arc. |

Mono: background darkest, dial middle, arc and dot brightest. The files have no
shadows, glows or highlights. The `.icon` file made in Icon Composer goes in `App/`
once it has been checked on a Mac.

## Menu bar

`MenuBar/imux-idle.svg` (ring, dot at the top) and `MenuBar/imux-running.svg`
(faint ring, arc and dot) are 18 pt template images in black and clear. The app uses
copies of them in `App/Assets.xcassets`, set to render as template images.

## Rules

- No shadows: not on cards, buttons or hover. Hover uses fill, border or scale.
- Light and dark, Apple contrast, Reduce Motion and Reduce Transparency respected.
- Persimmon is the default accent (#C2431B light, #FF7C4D dark).
