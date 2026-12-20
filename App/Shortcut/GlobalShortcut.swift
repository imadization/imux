import AppKit
import ImuxCore
import KeyboardShortcuts

extension KeyboardShortcuts.Name {
    /// Starts or stops the timer from any app. KeyboardShortcuts saves it in UserDefaults,
    /// inside the app's container. ⌃⌥Space would clash with macOS's "next input source".
    static let toggleTimer = Self("toggleTimer", initial: .init(.space, modifiers: [.control, .option, .command]))
}

extension KeyCombo {
    init(_ shortcut: KeyboardShortcuts.Shortcut) {
        self.init(carbonKeyCode: shortcut.carbonKeyCode, carbonModifiers: shortcut.carbonModifiers)
    }
}

extension KeyboardShortcuts.Shortcut {
    /// One key cap per modifier, then the key: ["⌃", "⌥", "⌘", "Space"].
    @MainActor
    var keyCaps: [String] {
        let modifierSymbols = modifiers.ks_symbolicRepresentation
        let key = String(description.dropFirst(modifierSymbols.count))
        return modifierSymbols.map(String.init) + [key]
    }

    /// The shortcut in words, for VoiceOver: "Control Option Command Space".
    @MainActor
    var spokenName: String {
        let words: [(NSEvent.ModifierFlags, String)] = [
            (.control, "Control"), (.option, "Option"), (.shift, "Shift"), (.command, "Command"),
        ]
        let modifierWords = words.filter { modifiers.contains($0.0) }.map(\.1)
        let key = keyCaps.last ?? ""
        return (modifierWords + [Self.spokenKeys[key] ?? key]).joined(separator: " ")
    }

    /// Names for the keys KeyboardShortcuts shows as symbols.
    private static let spokenKeys = [
        "↩": "Return", "⌫": "Delete", "⌦": "Forward Delete", "⎋": "Escape", "⇥": "Tab",
        "↖": "Home", "↘": "End", "⇞": "Page Up", "⇟": "Page Down",
        "←": "Left Arrow", "→": "Right Arrow", "↑": "Up Arrow", "↓": "Down Arrow",
    ]
}
