import Foundation

/// A key and its modifiers, such as ⌃⌥⌘Space, for the shortcut that starts and stops
/// the timer from any app.
///
/// Key codes are Carbon's virtual key codes (49 is Space), which is what macOS uses for
/// system-wide shortcuts. The app turns key presses and macOS's own shortcuts into these;
/// the rules for which combos imux accepts live here, so they can be tested.
public struct KeyCombo: Hashable, Sendable {
    public struct Modifiers: OptionSet, Hashable, Sendable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        public static let control = Modifiers(rawValue: 1 << 0)
        public static let option = Modifiers(rawValue: 1 << 1)
        public static let shift = Modifiers(rawValue: 1 << 2)
        public static let command = Modifiers(rawValue: 1 << 3)
    }

    public var keyCode: Int
    public var modifiers: Modifiers

    public init(keyCode: Int, modifiers: Modifiers) {
        self.keyCode = keyCode
        self.modifiers = modifiers
    }

    /// From Carbon's values, as KeyboardShortcuts and macOS's shortcut list give them.
    public init(carbonKeyCode: Int, carbonModifiers: Int) {
        var modifiers: Modifiers = []
        for (mask, modifier) in Self.carbonMasks where carbonModifiers & mask != 0 {
            modifiers.insert(modifier)
        }
        self.init(keyCode: carbonKeyCode, modifiers: modifiers)
    }

    /// Why imux won't take this combo, or nil if it will. A combo needs ⌃, or both ⌘ and ⌥:
    /// ⌘ alone would take shortcuts like ⌘C from every app, and ⌥ alone types accented letters.
    public var problem: ShortcutProblem? {
        if modifiers.contains(.control) || modifiers.isSuperset(of: [.command, .option]) {
            return nil
        }
        return .takesOtherAppsKeys
    }

    /// Whether macOS already uses exactly this combo.
    public func isTaken(by systemShortcuts: [KeyCombo]) -> Bool {
        systemShortcuts.contains(self)
    }

    public static let takenBySystemMessage =
        "macOS uses this shortcut too. Pick another, or turn it off in System Settings, Keyboard."

    /// Carbon's modifier masks: cmdKey, shiftKey, optionKey and controlKey.
    private static let carbonMasks: [(Int, Modifiers)] = [
        (256, .command), (512, .shift), (2048, .option), (4096, .control),
    ]
}

/// Why imux won't take a combo as the start and stop shortcut.
public enum ShortcutProblem: Equatable, Sendable {
    case takesOtherAppsKeys

    public var message: String {
        switch self {
        case .takesOtherAppsKeys: "Include ⌃, or both ⌘ and ⌥, so other apps keep their shortcuts."
        }
    }
}
