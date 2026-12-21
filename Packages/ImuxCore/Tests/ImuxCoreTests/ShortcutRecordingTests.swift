import Testing
@testable import ImuxCore

/// What the recorder does with each key or click while recording. Carbon key codes:
/// 53 Esc, 51 Delete, 117 forward delete, 48 Tab, 12 Q, 36 Return, 49 Space.
@Suite("Shortcut recording")
struct ShortcutRecordingTests {
    func outcome(_ keyCode: Int, _ modifiers: KeyCombo.Modifiers = []) -> ShortcutRecording.Outcome {
        ShortcutRecording.outcome(for: .key(KeyCombo(keyCode: keyCode, modifiers: modifiers)))
    }

    @Test func escapeCancels() {
        #expect(outcome(53) == .cancel)
    }

    @Test(arguments: [51, 117])
    func deleteTurnsTheShortcutOff(keyCode: Int) {
        #expect(outcome(keyCode) == .turnOff)
    }

    @Test func aClickAnywhereStopsRecordingAndStillWorks() {
        #expect(ShortcutRecording.outcome(for: .click) == .cancelAndPassOn)
    }

    @Test(arguments: [[], [.shift]] as [KeyCombo.Modifiers])
    func tabStopsRecordingAndMovesFocus(modifiers: KeyCombo.Modifiers) {
        #expect(outcome(48, modifiers) == .cancelAndPassOn)
    }

    @Test func anAllowedComboIsSaved() {
        let combo = KeyCombo(keyCode: 49, modifiers: [.control, .option, .command])
        #expect(ShortcutRecording.outcome(for: .key(combo)) == .save(combo))
    }

    @Test func recordingShowsTheHint() {
        #expect(ShortcutRecording.note(isRecording: true, problem: nil, isTakenBySystem: false) == "Esc cancels. Delete turns the shortcut off.")
    }

    @Test func aProblemReplacesTheHint() {
        #expect(ShortcutRecording.note(isRecording: true, problem: .takesOtherAppsKeys, isTakenBySystem: true) == ShortcutProblem.takesOtherAppsKeys.message)
    }

    @Test func atRestOnlyAClashShows() {
        #expect(ShortcutRecording.note(isRecording: false, problem: nil, isTakenBySystem: true) == KeyCombo.takenBySystemMessage)
        #expect(ShortcutRecording.note(isRecording: false, problem: nil, isTakenBySystem: false) == nil)
    }

    @Test func quitReturnAndEscapeWithCommandKeepRecording() {
        #expect(outcome(12, [.command]) == .keepRecording(.takesOtherAppsKeys))
        #expect(outcome(36) == .keepRecording(.takesOtherAppsKeys))
        #expect(outcome(53, [.command]) == .keepRecording(.takesOtherAppsKeys))
    }
}
