import Foundation
import Testing
@testable import ImuxCore

/// The lock that keeps imux to one running copy. Two lock objects stand in for two copies:
/// a flock belongs to the open file, so they conflict even within one process.
@Suite("Instance lock")
final class InstanceLockTests {
    /// A fresh folder for each test, removed when the test is done.
    let root = FileManager.default.temporaryDirectory
        .appendingPathComponent("imux-lock-\(UUID().uuidString)", isDirectory: true)
    /// A lock path whose folder doesn't exist yet.
    var url: URL {
        root.appendingPathComponent("sub", isDirectory: true).appendingPathComponent("imux.lock")
    }

    deinit {
        try? FileManager.default.removeItem(at: root)
    }

    @Test func theFirstCopyGetsTheLock() throws {
        #expect(try InstanceLock(url: url).acquire())
    }

    @Test func aSecondCopyIsRefusedWhileTheFirstHoldsIt() throws {
        let first = InstanceLock(url: url)
        let second = InstanceLock(url: url)
        #expect(try first.acquire())
        #expect(try !second.acquire())
    }

    @Test func theLockIsFreeAgainAfterRelease() throws {
        let first = InstanceLock(url: url)
        let second = InstanceLock(url: url)
        #expect(try first.acquire())
        #expect(try !second.acquire())
        first.release()
        #expect(try second.acquire())
    }

    @Test func theLockIsFreeAgainWhenTheHolderGoesAway() throws {
        let second = InstanceLock(url: url)
        do {
            let first = InstanceLock(url: url)
            #expect(try first.acquire())
            #expect(try !second.acquire())
        }
        #expect(try second.acquire())
    }

    @Test func acquiringTwiceStaysTrue() throws {
        let lock = InstanceLock(url: url)
        #expect(try lock.acquire())
        #expect(try lock.acquire())
        // Still held: the second call didn't let go of it.
        #expect(try !InstanceLock(url: url).acquire())
    }

    @Test func theFolderIsCreated() throws {
        _ = try InstanceLock(url: url).acquire()
        #expect(FileManager.default.fileExists(atPath: url.deletingLastPathComponent().path(percentEncoded: false)))
    }

    @Test func anUnusablePathThrows() {
        #expect(throws: (any Error).self) {
            try InstanceLock(url: URL(fileURLWithPath: "/dev/null/imux.lock")).acquire()
        }
    }

    @Test func theLockSitsNextToTheTimeLog() throws {
        #expect(try InstanceLock.defaultURL().lastPathComponent == "imux.lock")
        #expect(
            try InstanceLock.defaultURL().deletingLastPathComponent()
                == FileTimeLogStore.defaultURL().deletingLastPathComponent()
        )
    }

    @Test func theMessageNamesTheOtherCopy() {
        #expect(
            InstanceLock.alreadyRunningMessage(path: "/Applications/imux.app")
                == "imux is already running from /Applications/imux.app. Quit that copy first; this one has closed."
        )
        #expect(
            InstanceLock.alreadyRunningMessage(path: nil)
                == "imux is already running from another copy. Quit that copy first; this one has closed."
        )
    }

    @Test func aFolderPathLosesItsTrailingSlash() {
        // An app bundle's URL is a folder, and path(percentEncoded:) keeps its final slash.
        #expect(
            InstanceLock.alreadyRunningMessage(path: "/Applications/imux.app/")
                == "imux is already running from /Applications/imux.app. Quit that copy first; this one has closed."
        )
    }
}
