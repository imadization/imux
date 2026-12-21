import AppKit
import SwiftUI

// imux's design tokens. The values come from docs/design.md: change them there first,
// then here. Views use these names, never one-off numbers.

/// The named springs. Every animation uses one of these.
enum Motion {
    /// Presses, toggles, Start and Stop.
    static let quick = Animation.spring(duration: 0.38, bounce: 0.12)
    /// Panels opening, cards, lists that unfold.
    static let settle = Animation.spring(duration: 0.64, bounce: 0.15)
    /// Layout changes, list reflow, the tab lens.
    static let glide = Animation.spring(duration: 0.74, bounce: 0)
    /// Tooltips and small popups.
    static let pop = Animation.spring(duration: 0.56, bounce: 0.25)
    /// What every spring becomes under Reduce Motion: a short cross-fade.
    static let reduced = Animation.easeOut(duration: 0.14)
}

extension Animation {
    /// This animation, or the short cross-fade when Reduce Motion is on.
    func reducingMotion(_ reduceMotion: Bool) -> Animation {
        reduceMotion ? Motion.reduced : self
    }
}

/// Corner radii. Nested shapes are concentric: inner radius = outer radius - padding.
enum Radius {
    /// Rows in the menu bar panel.
    static let panelRow: CGFloat = 10
    /// Cards in the menu bar panel.
    static let panelCard: CGFloat = 14
    /// The shortcut recorder's button, and the key caps 5 pt inside it (9 - 5).
    static let recorder: CGFloat = 9
    static let keyCap: CGFloat = 4
}

enum Space {
    /// Inside the menu bar panel's edge.
    static let panelPadding: CGFloat = 16
    /// Inside a row, between its fill and its content.
    static let rowPadding: CGFloat = 10
    static let rowHeight: CGFloat = 34
}

/// The neutral fills, for light and dark.
enum Neutral {
    /// Quiet surfaces: ink at 5% in light, white at 6% in dark.
    static let fill = Color(light: NSColor(ink: 0.05), dark: NSColor(white: 1, alpha: 0.06))
    /// Hover, pressed and selected: ink at 9% in light, white at 11% in dark.
    static let fill2 = Color(light: NSColor(ink: 0.09), dark: NSColor(white: 1, alpha: 0.11))
    /// Hairlines: ink at 10% in light, white at 11% in dark.
    static let line = Color(light: NSColor(ink: 0.10), dark: NSColor(white: 1, alpha: 0.11))
    /// A switch that's on, such as Open at login: a grey close to the Mac's Graphite
    /// accent, so the accent stays on Start and Stop. Not ink, which in dark mode is near
    /// white under the switch's white knob.
    static let switchOn = Color(nsColor: .systemGray)
}

private extension NSColor {
    /// The light-mode ink, #17181B, at `alpha`.
    convenience init(ink alpha: CGFloat) {
        self.init(srgbRed: 0x17 / 255, green: 0x18 / 255, blue: 0x1B / 255, alpha: alpha)
    }
}

private extension Color {
    init(light: NSColor, dark: NSColor) {
        self.init(nsColor: NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
        })
    }
}
