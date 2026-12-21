import Foundation
import ImuxCore
import Testing
@testable import ImuxStore

@Suite("Store location and messages")
struct StoreLocationTests {
    @Test func theGroupComesFromTheBuild() {
        #expect(StoreLocation.groupIdentifier(infoValue: "ABCDE12345.app.imux") == "ABCDE12345.app.imux")
    }

    @Test func aMissingOrUnexpandedGroupIsNone() {
        #expect(StoreLocation.groupIdentifier(infoValue: nil) == nil)
        #expect(StoreLocation.groupIdentifier(infoValue: "") == nil)
        #expect(StoreLocation.groupIdentifier(infoValue: "$(IMUX_APP_GROUP)") == nil)
        #expect(StoreLocation.groupIdentifier(infoValue: 42) == nil)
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
        #expect(StoreMessages.message(for: SharedStoreError.storeMissing) == "imux can't find its store. Your time log's backup is time-log-v1-backup.json.")
        #expect(StoreMessages.message(for: SharedStoreError.folderUnavailable) == "imux can't open its shared folder. Your time log is untouched.")
        #expect(StoreMessages.message(for: SharedStoreError.notReady) == "Open imux to finish setting up.")
        #expect(StoreMessages.message(for: SharedStoreError.busy) == "imux couldn't save that change. Your time log is unchanged.")
    }

    @Test func otherErrorsReadAsBefore() {
        #expect(StoreMessages.message(for: TimeLogStoreError.unreadable("x")) == TimerService.message(for: TimeLogStoreError.unreadable("x")))
        #expect(StoreMessages.message(for: TimerError.alreadyRunning) == "The timer is already running.")
    }
}
