import Testing
@testable import ImuxCore

/// The rules for the start and stop shortcut. Key codes are Carbon's: 49 is Space,
/// 17 is T, 40 is K, 8 is C, 14 is E.
@Suite("Key combos")
struct KeyComboTests {
    @Test(arguments: [
        (49, [.control, .option, .command]), (49, [.control]), (17, [.command, .option]), (40, [.control, .shift]),
    ] as [(Int, KeyCombo.Modifiers)])
    func allowed(keyCode: Int, modifiers: KeyCombo.Modifiers) {
        #expect(KeyCombo(keyCode: keyCode, modifiers: modifiers).problem == nil)
    }

    @Test(arguments: [
        (49, []), (49, [.shift]), (8, [.command]), (8, [.command, .shift]), (14, [.option]), (14, [.option, .shift]),
    ] as [(Int, KeyCombo.Modifiers)])
    func notAllowed(keyCode: Int, modifiers: KeyCombo.Modifiers) {
        #expect(KeyCombo(keyCode: keyCode, modifiers: modifiers).problem == .takesOtherAppsKeys)
    }

    @Test func carbonModifiersMap() {
        #expect(
            KeyCombo(carbonKeyCode: 49, carbonModifiers: 4096 + 2048 + 256)
                == KeyCombo(keyCode: 49, modifiers: [.control, .option, .command])
        )
        #expect(KeyCombo(carbonKeyCode: 49, carbonModifiers: 512).modifiers == [.shift])
    }

    @Test func clashNeedsTheSameKeyAndModifiers() {
        let macOS = [KeyCombo(keyCode: 49, modifiers: [.control, .option])]  // next input source
        #expect(KeyCombo(keyCode: 49, modifiers: [.control, .option]).isTaken(by: macOS))
        #expect(!KeyCombo(keyCode: 49, modifiers: [.control, .option, .command]).isTaken(by: macOS))
        #expect(!KeyCombo(keyCode: 49, modifiers: [.control, .option, .shift]).isTaken(by: macOS))
    }
}
