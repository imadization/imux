/// What the shortcut recorder does with the next key or click while it's recording.
///
/// While recording, every key press in imux goes to the recorder, so this decides what
/// each one means. A click anywhere, or Tab, means the person moved on: recording stops
/// and the click or Tab still does its usual job.
public enum ShortcutRecording {
    public enum Input: Equatable, Sendable {
        case key(KeyCombo)
        /// A click anywhere in imux, the recorder included.
        case click
    }

    public enum Outcome: Equatable, Sendable {
        /// Esc: stop and keep the shortcut as it was.
        case cancel
        /// A click or Tab: stop, keep the shortcut, and let the event through.
        case cancelAndPassOn
        /// Delete or forward delete: turn the shortcut off.
        case turnOff
        /// A combo imux won't take: say why and keep recording.
        case keepRecording(ShortcutProblem)
        case save(KeyCombo)
    }

    public static func outcome(for input: Input) -> Outcome {
        guard case .key(let combo) = input else { return .cancelAndPassOn }
        switch (combo.keyCode, combo.modifiers) {
        case (escape, []): return .cancel
        case (delete, []), (forwardDelete, []): return .turnOff
        case (tab, []), (tab, [.shift]): return .cancelAndPassOn
        default: break
        }
        if let problem = combo.problem {
            return .keepRecording(problem)
        }
        return .save(combo)
    }

    /// Shown under the recorder while it's waiting for a combo, so the two ways out are
    /// known without trying them.
    public static let recordingHint = "Esc cancels. Delete turns the shortcut off."

    /// The one line under the recorder. While recording: why the last combo wasn't taken,
    /// or else the hint. At rest: a warning only when macOS uses the shortcut too.
    public static func note(isRecording: Bool, problem: ShortcutProblem?, isTakenBySystem: Bool) -> String? {
        if isRecording { return problem?.message ?? recordingHint }
        return isTakenBySystem ? KeyCombo.takenBySystemMessage : nil
    }

    // Carbon virtual key codes.
    private static let escape = 53
    private static let delete = 51
    private static let forwardDelete = 117
    private static let tab = 48
}
