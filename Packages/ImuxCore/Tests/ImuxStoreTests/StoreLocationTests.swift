import Foundation
import ImuxCore
import Testing
@testable import ImuxStore

@Suite("Store location and messages")
struct StoreLocationTests {
    @Test func theGroupComesFromTheBuild() throws {
        #expect(try StoreLocation.groupIdentifier(infoValue: "ABCDE12345.app.imux") == "ABCDE12345.app.imux")
    }

    @Test func aMissingOrUnexpandedGroupIsUnavailable() {
        for value: Any? in [nil, "", "$(IMUX_APP_GROUP)", 42] {
            #expect(throws: SharedStoreError.folderUnavailable) {
                try StoreLocation.groupIdentifier(infoValue: value)
            }
        }
    }

    @Test func aBuildWithoutATeamIsRefused() {
        // With no team, the prefix is empty. A store made there would sit where no signed
        // build ever looks, so imux says what's missing instead.
        for value in ["app.imux", "abcde12345.app.imux", "ABCDE1234.app.imux", ".app.imux"] {
            #expect(throws: SharedStoreError.noSigningTeam) {
                try StoreLocation.groupIdentifier(infoValue: value)
            }
        }
    }

    @Test func theSharedFolderSitsInTheGroupsApplicationSupport() {
        let container = URL(fileURLWithPath: "/Users/someone/Library/Group Containers/ABCDE12345.app.imux", isDirectory: true)
        let folder = StoreLocation.sharedFolder(inContainer: container)
        #expect(folder.path(percentEncoded: false) == "/Users/someone/Library/Group Containers/ABCDE12345.app.imux/Library/Application Support/imux/")
    }

    @Test func theOldFolderHoldsTheOldLog() throws {
        let legacy = try StoreLocation.legacyFolder()
        #expect(try legacy == FileTimeLogStore.defaultURL().deletingLastPathComponent())
    }

    @Test func theGroupLockSitsInTheSharedFolder() {
        let folder = URL(fileURLWithPath: "/tmp/shared", isDirectory: true)
        #expect(StoreLocation.instanceLockURL(inSharedFolder: folder).path(percentEncoded: false) == "/tmp/shared/imux.lock")
    }

    @Test func storeErrorsSayWhatHappened() {
        #expect(StoreMessages.message(for: SharedStoreError.moveFailed) == "imux couldn't move your time log into its new store. The file is untouched.")
        #expect(StoreMessages.message(for: SharedStoreError.storeMissing) == "imux can't find its store. Your time log is safe in a backup file, time-log-v1-backup, next to time-log.json.")
        #expect(StoreMessages.message(for: SharedStoreError.otherCopyRunning) == "Another copy of imux is running. Quit it, then open imux again. Your time log is untouched.")
        #expect(StoreMessages.message(for: SharedStoreError.folderUnavailable) == "imux can't open its shared folder. Your time log is untouched.")
        #expect(StoreMessages.message(for: SharedStoreError.notReady) == "Open imux to finish setting up.")
        #expect(StoreMessages.message(for: SharedStoreError.busy) == "imux couldn't save that change. Your time log is unchanged.")
        #expect(StoreMessages.message(for: SharedStoreError.noSigningTeam) == "This build of imux has no signing team, so it can't open its shared folder. Set DEVELOPMENT_TEAM in Config/Local.xcconfig.")
    }

    @Test func otherErrorsReadAsBefore() {
        #expect(StoreMessages.message(for: TimeLogStoreError.unreadable("x")) == TimerService.message(for: TimeLogStoreError.unreadable("x")))
        #expect(StoreMessages.message(for: TimerError.alreadyRunning) == "The timer is already running.")
    }

    @Test func launchErrorsSayTheLogWasntOpened() {
        #expect(StoreMessages.launchMessage(for: CocoaError(.fileReadCorruptFile)) == "imux couldn't open your time log. Nothing was changed.")
        #expect(StoreMessages.launchMessage(for: SharedStoreError.moveFailed) == StoreMessages.message(for: SharedStoreError.moveFailed))
        #expect(StoreMessages.launchMessage(for: TimeLogStoreError.newerVersion(3)) == "Your time log was saved by a newer imux. Update imux to open it.")
    }
}
