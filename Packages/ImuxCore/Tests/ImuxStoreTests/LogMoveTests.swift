import Foundation
import ImuxCore
import Testing
@testable import ImuxStore

/// A log shaped like a real one, with the awkward cases in it, written out of order.
func fixtureLog() -> TimeLog {
    let general = Project(name: "General")
    let orbit = Project(name: "Orbit dashboard")
    let site = Project(name: "Marketing site")
    let together = date("2026-12-19 10:00")
    let entries = [
        // Still running, started half a second past the minute.
        TimeEntry(projectID: orbit.id, start: date("2026-12-21 09:00").addingTimeInterval(0.5)),
        // Across midnight in Dhaka.
        TimeEntry(projectID: orbit.id, start: date("2026-12-20 23:30", in: "Asia/Dhaka"), end: date("2026-12-21 01:15", in: "Asia/Dhaka")),
        // Two entries that start at the same moment, as after the clock moved back.
        TimeEntry(projectID: general.id, start: together, end: together),
        // Fractions of a second.
        TimeEntry(projectID: general.id, start: date("2026-12-18 08:00").addingTimeInterval(0.25), end: date("2026-12-18 09:13:07").addingTimeInterval(0.75)),
        // The night the clocks went forward in London.
        TimeEntry(projectID: site.id, start: date("2026-03-29 00:30", in: "Europe/London"), end: date("2026-03-29 03:30", in: "Europe/London")),
        TimeEntry(projectID: orbit.id, start: together, end: together.addingTimeInterval(2700)),
    ]
    return TimeLog(projects: [general, orbit, site], entries: entries, currentProjectID: orbit.id)
}

extension TemporaryFolder {
    var legacyFile: URL { legacyFolder.appendingPathComponent(LogMove.legacyFileName) }

    func backupFile(_ number: Int = 1) -> URL {
        legacyFolder.appendingPathComponent(LogMove.backupFileName(number))
    }

    var storeFile: URL { SharedTimeLogStore.storeURL(in: storeFolder) }

    /// Writes `log` as an old `time-log.json` and returns its bytes.
    @discardableResult
    func writeLegacy(_ log: TimeLog = fixtureLog()) throws -> Data {
        try FileTimeLogStore(url: legacyFile).save(log)
        return try Data(contentsOf: legacyFile)
    }

    func writeLegacy(bytes: String) throws {
        try FileManager.default.createDirectory(at: legacyFolder, withIntermediateDirectories: true)
        try Data(bytes.utf8).write(to: legacyFile)
    }

    func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path(percentEncoded: false))
    }

    func move(
        crash: LogMove.Step? = nil,
        alterImport: (@Sendable (TimeLog) -> TimeLog)? = nil,
        anotherCopyIsRunning: Bool = false,
        onSaved: @escaping @Sendable () -> Void = {}
    ) -> LogMove {
        var move = LogMove(
            legacyFolder: legacyFolder,
            storeFolder: storeFolder,
            anotherCopyIsRunning: { anotherCopyIsRunning },
            onSaved: onSaved
        )
        move.crash = crash
        move.alterImport = alterImport
        return move
    }
}

/// What a stub says, read back.
private struct StubContents: Decodable {
    var version: Int
    var movedTo: String
    var backup: String
}

@Suite("Moving the old log")
struct LogMoveTests {
    @Test func aNewInstallStartsFreshAndReady() throws {
        let folder = TemporaryFolder()

        let (store, outcome) = try folder.move().run()

        #expect(outcome == .startedFresh)
        let log = try store.load()
        #expect(log.projects.map(\.name) == ["General"])
        #expect(log.entries.isEmpty)
        #expect(!folder.exists(folder.legacyFile))
        #expect(!folder.exists(folder.backupFile()))
    }

    @Test func aV1LogMovesWhole() throws {
        let folder = TemporaryFolder()
        let original = try folder.writeLegacy()
        let expected = try FileTimeLogStore.decode(original)

        let (store, outcome) = try folder.move().run()

        #expect(outcome == .moved(projects: 3, entries: 6))
        #expect(try store.load() == expected)
        #expect(try store.isReady)
        #expect(try Data(contentsOf: folder.backupFile()) == original)
        let stub = try JSONDecoder().decode(StubContents.self, from: Data(contentsOf: folder.legacyFile))
        #expect(stub.version == 2)
        #expect(stub.backup == LogMove.backupFileName(1))
        // The running entry is still running: the move never stops the timer.
        #expect(try store.load().running?.start == date("2026-12-21 09:00").addingTimeInterval(0.5))
    }

    @Test func theOldReaderRefusesTheStub() throws {
        let folder = TemporaryFolder()
        try folder.writeLegacy()
        _ = try folder.move().run()

        // What imux from before the move does with the file.
        #expect(throws: TimeLogStoreError.newerVersion(2)) {
            try FileTimeLogStore(url: folder.legacyFile).load()
        }
    }

    @Test func aSecondRunChangesNothing() throws {
        let folder = TemporaryFolder()
        try folder.writeLegacy()
        let (first, _) = try folder.move().run()
        let generation = try first.generation()
        let stub = try Data(contentsOf: folder.legacyFile)

        let (second, outcome) = try folder.move().run()

        #expect(outcome == .alreadyMoved)
        #expect(try second.generation() == generation)
        #expect(try Data(contentsOf: folder.legacyFile) == stub)
        #expect(!folder.exists(folder.backupFile(2)))
    }

    @Test(arguments: [LogMove.Step.afterBackup, .afterImport, .afterVerify, .afterStub])
    func aCrashAfterAnyStepFinishesNextTime(step: LogMove.Step) throws {
        let folder = TemporaryFolder()
        let original = try folder.writeLegacy()
        let expected = try FileTimeLogStore.decode(original)

        #expect(throws: LogMove.Crash.self) { try folder.move(crash: step).run() }
        let (store, outcome) = try folder.move().run()

        #expect(outcome == (step == .afterStub ? .finishedEarlierMove : .moved(projects: 3, entries: 6)))
        #expect(try store.load() == expected)
        #expect(try Data(contentsOf: folder.backupFile()) == original)
        #expect(!folder.exists(folder.backupFile(2)))
        #expect(throws: TimeLogStoreError.newerVersion(2)) {
            try FileTimeLogStore(url: folder.legacyFile).load()
        }
    }

    @Test func theWidgetCantSeeAMoveThatHasntFinished() throws {
        let folder = TemporaryFolder()
        try folder.writeLegacy()
        #expect(throws: LogMove.Crash.self) { try folder.move(crash: .afterVerify).run() }

        let widget = try SharedTimeLogStore(folder: folder.storeFolder, role: .widget)
        #expect(throws: SharedStoreError.notReady) { try widget.load() }
        #expect(throws: SharedStoreError.notReady) {
            try widget.update { try $0.stop(at: date("2026-12-21 10:00")) }
        }
    }

    @Test func anUnreadableFileStopsTheMove() throws {
        let folder = TemporaryFolder()
        try folder.writeLegacy(bytes: "not json")

        #expect(throws: TimeLogStoreError.self) { try folder.move().run() }
        #expect(try String(contentsOf: folder.legacyFile, encoding: .utf8) == "not json")
        #expect(!folder.exists(folder.storeFile))
        #expect(!folder.exists(folder.backupFile()))
    }

    @Test func aNewerFileStopsTheMove() throws {
        let folder = TemporaryFolder()
        let newer = #"{"version": 99, "somethingNew": true}"#
        try folder.writeLegacy(bytes: newer)

        #expect(throws: TimeLogStoreError.newerVersion(99)) { try folder.move().run() }
        #expect(try String(contentsOf: folder.legacyFile, encoding: .utf8) == newer)
        #expect(!folder.exists(folder.storeFile))
    }

    @Test func theStubWithoutAStoreIsStoreMissing() throws {
        let folder = TemporaryFolder()
        try folder.writeLegacy()
        _ = try folder.move().run()
        try FileManager.default.removeItem(at: folder.storeFolder)

        #expect(throws: SharedStoreError.storeMissing) { try folder.move().run() }
        // Never an empty store in its place.
        #expect(!folder.exists(folder.storeFile))
    }

    @Test func theStubWithAnEmptyStoreIsStoreMissing() throws {
        let folder = TemporaryFolder()
        try folder.writeLegacy()
        _ = try folder.move().run()
        try FileManager.default.removeItem(at: folder.storeFolder)
        _ = try SharedTimeLogStore(folder: folder.storeFolder, role: .app)

        #expect(throws: SharedStoreError.storeMissing) { try folder.move().run() }
        #expect(try SharedTimeLogStore(folder: folder.storeFolder, role: .app).setupState() == nil)
    }

    @Test func aMissingFileWithABackupIsStoreMissing() throws {
        let folder = TemporaryFolder()
        let original = try folder.writeLegacy()
        try original.write(to: folder.backupFile())
        try FileManager.default.removeItem(at: folder.legacyFile)

        #expect(throws: SharedStoreError.storeMissing) { try folder.move().run() }
        #expect(!folder.exists(folder.storeFile))
    }

    @Test func aDifferentBackupIsNeverOverwritten() throws {
        let folder = TemporaryFolder()
        let original = try folder.writeLegacy()
        let older = Data(#"{"version": 1, "older": true}"#.utf8)
        try older.write(to: folder.backupFile())

        _ = try folder.move().run()

        #expect(try Data(contentsOf: folder.backupFile()) == older)
        #expect(try Data(contentsOf: folder.backupFile(2)) == original)
        let stub = try JSONDecoder().decode(StubContents.self, from: Data(contentsOf: folder.legacyFile))
        #expect(stub.backup == LogMove.backupFileName(2))
    }

    @Test func aV1FileBesideAReadyStoreIsLeftAlone() throws {
        let folder = TemporaryFolder()
        try folder.writeLegacy()
        let (first, _) = try folder.move().run()
        let moved = try first.load()
        // Someone deleted the stub and an older imux started a new log.
        try FileManager.default.removeItem(at: folder.legacyFile)
        let stray = try folder.writeLegacy(.empty())

        let (store, outcome) = try folder.move().run()

        #expect(outcome == .alreadyMoved)
        #expect(try store.load() == moved)
        #expect(try Data(contentsOf: folder.legacyFile) == stray)
    }

    @Test func aMismatchWipesTheStoreAndKeepsTheFile() throws {
        let folder = TemporaryFolder()
        let original = try folder.writeLegacy()
        let dropOne: @Sendable (TimeLog) -> TimeLog = { log in
            var log = log
            log.entries.removeLast()
            return log
        }

        #expect(throws: SharedStoreError.moveFailed) { try folder.move(alterImport: dropOne).run() }
        #expect(try Data(contentsOf: folder.legacyFile) == original)
        let store = try SharedTimeLogStore(folder: folder.storeFolder, role: .app)
        #expect(try store.setupState() == SetupState(ready: false, hasMoveRecord: false))
        #expect(try store.storedLog()?.entries.isEmpty == true)

        // Once the cause is gone, the next launch moves the log.
        let (moved, outcome) = try folder.move().run()
        #expect(outcome == .moved(projects: 3, entries: 6))
        #expect(try moved.load() == FileTimeLogStore.decode(original))
    }

    @Test func aFileThatCantBeCheckedStopsTheMove() throws {
        let folder = TemporaryFolder()
        let original = try folder.writeLegacy()

        try withFolderLockedOut(folder.legacyFolder) {
            #expect(throws: TimeLogStoreError.self) { try folder.move().run() }
        }
        // Nothing looks set up, so the next launch, with access back, moves the log whole.
        #expect(!folder.exists(folder.storeFile))
        #expect(try Data(contentsOf: folder.legacyFile) == original)
        let (store, outcome) = try folder.move().run()
        #expect(outcome == .moved(projects: 3, entries: 6))
        #expect(try store.load() == FileTimeLogStore.decode(original))
    }

    @Test func aFolderThatCantBeCheckedIsNotANewInstall() throws {
        let folder = TemporaryFolder()

        try withFolderLockedOut(folder.legacyFolder) {
            #expect(throws: TimeLogStoreError.self) { try folder.move().run() }
        }
        #expect(!folder.exists(folder.storeFile))
    }

    @Test func theMoveWaitsForOtherCopiesToQuit() throws {
        let folder = TemporaryFolder()
        let original = try folder.writeLegacy()

        #expect(throws: SharedStoreError.otherCopyRunning) {
            try folder.move(anotherCopyIsRunning: true).run()
        }
        #expect(try Data(contentsOf: folder.legacyFile) == original)
        #expect(!folder.exists(folder.backupFile()))
        #expect(!folder.exists(folder.storeFile))
        #expect(try folder.move().run().outcome == .moved(projects: 3, entries: 6))
    }

    @Test func aNewInstallWaitsForOtherCopiesToQuit() throws {
        let folder = TemporaryFolder()

        #expect(throws: SharedStoreError.otherCopyRunning) {
            try folder.move(anotherCopyIsRunning: true).run()
        }
        #expect(!folder.exists(folder.storeFile))
    }

    @Test func anotherCopyDoesntMatterOnceTheStoreIsReady() throws {
        let folder = TemporaryFolder()
        try folder.writeLegacy()
        _ = try folder.move().run()

        #expect(try folder.move(anotherCopyIsRunning: true).run().outcome == .alreadyMoved)
    }

    @Test func settingUpSignalsOnce() throws {
        let folder = TemporaryFolder()
        try folder.writeLegacy()
        let saves = Counter()

        _ = try folder.move(onSaved: saves.increment).run()
        #expect(saves.value == 1)
        _ = try folder.move(onSaved: saves.increment).run()
        #expect(saves.value == 1)
    }

    @Test func aNewInstallSignals() throws {
        let folder = TemporaryFolder()
        let saves = Counter()

        _ = try folder.move(onSaved: saves.increment).run()

        #expect(saves.value == 1)
    }
}
