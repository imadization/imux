import Testing
@testable import ImuxCore

/// What the "Open at login" row shows for each status macOS reports, and after a flip.
@Suite("Login item")
struct LoginItemTests {
    @Test(arguments: [(.on, true), (.off, false), (.needsApproval, false)] as [(LoginItemStatus, Bool)])
    func onlyEnabledIsOn(status: LoginItemStatus, isOn: Bool) {
        #expect(LoginItemState(status: status).isOn == isOn)
    }

    @Test func onAndOffAreQuiet() {
        for status in [LoginItemStatus.on, .off] {
            #expect(LoginItemState(status: status).note == nil)
            #expect(!LoginItemState(status: status).showsOpenLoginItems)
        }
    }

    @Test func needsApprovalSaysWhereAndOffersTheButton() {
        let state = LoginItemState(status: .needsApproval)
        #expect(state.note == "Off in System Settings, Login Items & Extensions.")
        #expect(state.showsOpenLoginItems)
    }

    @Test func gettingWhatWasAskedForIsSuccess() {
        #expect(LoginItemState.after(.turnOn, status: .on) == LoginItemState(status: .on))
        #expect(LoginItemState.after(.turnOn, status: .on).isOn)
        #expect(LoginItemState.after(.turnOff, status: .off) == LoginItemState(status: .off))
    }

    @Test func approvalKeepsItsOwnNote() {
        #expect(LoginItemState.after(.turnOn, status: .needsApproval) == LoginItemState(status: .needsApproval))
        #expect(LoginItemState.after(.turnOn, status: .needsApproval).note == "Off in System Settings, Login Items & Extensions.")
        #expect(LoginItemState.after(.turnOff, status: .needsApproval) == LoginItemState(status: .needsApproval))
    }

    @Test func aChangeThatDidntHappenShowsMacOSsStateAndSaysSo() {
        let stillOff = LoginItemState.after(.turnOn, status: .off)
        #expect(!stillOff.isOn)
        #expect(stillOff.note == "macOS didn't make the change. Try in System Settings, Login Items & Extensions.")
        #expect(stillOff.showsOpenLoginItems)
        let stillOn = LoginItemState.after(.turnOff, status: .on)
        #expect(stillOn.isOn)
        #expect(stillOn.note == LoginItemState.failedNote)
    }
}
