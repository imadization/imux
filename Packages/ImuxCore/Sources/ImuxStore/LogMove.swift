import Foundation
import ImuxCore

/// Moves the time log from the app's own container (`time-log.json`) into the shared store,
/// once, without losing an entry.
///
/// The app runs it at launch, before the timer loads, holding the store's write lock the
/// whole time. The steps:
/// 1. back the file up byte for byte, and flush the backup to disk;
/// 2. import it into the store, which isn't ready yet, so nothing else reads or writes it;
/// 3. check that the store holds exactly the file's log;
/// 4. replace the file with a stub that imux from before the move refuses to open;
/// 5. mark the store ready.
///
/// A crash before the stub means the next launch simply starts again, with the same file and
/// the same backup. A crash after it means the next launch only marks the store ready.
///
/// Nothing is set up while another copy of imux runs: a copy from before the instance lock
/// keeps its own copy of the log and would write it back over the stub.
public struct LogMove: Sendable {
    public enum Outcome: Equatable, Sendable {
        /// A new install: the store starts with one "General" project.
        case startedFresh
        /// The old log moved in.
        case moved(projects: Int, entries: Int)
        /// An earlier launch moved the log in but stopped before marking the store ready.
        case finishedEarlierMove
        /// The store was already set up. Anything in the old folder is left alone.
        case alreadyMoved
    }

    /// Points where tests stop the move, the way a crash would.
    enum Step: Sendable, CaseIterable {
        case afterBackup, afterImport, afterVerify, afterStub
    }

    struct Crash: Error {}

    public static let legacyFileName = "time-log.json"
    /// imux from before the move reads only version 1, and leaves a newer file untouched.
    static let stubVersion = 2

    public let legacyFolder: URL
    public let storeFolder: URL
    private let anotherCopyIsRunning: @Sendable () -> Bool
    private let onSaved: @Sendable () -> Void
    /// Tests only: stop at this step, as a crash would.
    var crash: Step?
    /// Tests only: change what gets imported, to see a mismatch caught.
    var alterImport: (@Sendable (TimeLog) -> TimeLog)?

    /// `legacyFolder` holds `time-log.json` in the app's own container; `storeFolder` is the
    /// shared folder in the App Group container. `anotherCopyIsRunning` says whether macOS lists
    /// another imux with this bundle id. `onSaved` goes to the store it opens, and runs once
    /// after the store is set up.
    public init(
        legacyFolder: URL,
        storeFolder: URL,
        anotherCopyIsRunning: @escaping @Sendable () -> Bool = { false },
        onSaved: @escaping @Sendable () -> Void = {}
    ) {
        self.legacyFolder = legacyFolder
        self.storeFolder = storeFolder
        self.anotherCopyIsRunning = anotherCopyIsRunning
        self.onSaved = onSaved
    }

    /// `time-log-v1-backup.json`, then `time-log-v1-backup-2.json` and so on.
    static func backupFileName(_ number: Int) -> String {
        number == 1 ? "time-log-v1-backup.json" : "time-log-v1-backup-\(number).json"
    }

    /// Moves the old log in if that hasn't happened yet, and returns the store, ready to use.
    ///
    /// Throws `TimeLogStoreError` when the old file can't be read, or even checked for, or is
    /// from a newer imux; `SharedStoreError.otherCopyRunning` when another copy runs;
    /// `SharedStoreError.storeMissing` when the log has moved but its store is gone; and
    /// `SharedStoreError.moveFailed` when the copy didn't match. In each case the old file and
    /// any backup stay as they were, and no empty store is left looking ready.
    public func run() throws -> (store: SharedTimeLogStore, outcome: Outcome) {
        try FileManager.default.createDirectory(at: storeFolder, withIntermediateDirectories: true)
        let result = try WriteLock.hold(in: storeFolder, waitingUpTo: SharedTimeLogStore.lockWait) {
            try runHoldingTheLock()
        }
        // Setting up saved without `update`, so tell other processes here.
        if result.outcome != .alreadyMoved { onSaved() }
        return result
    }

    private func runHoldingTheLock() throws -> (store: SharedTimeLogStore, outcome: Outcome) {
        // Never open (and so create) a store before knowing one belongs here.
        var existing: SharedTimeLogStore?
        if try SharedTimeLogStore.exists(in: storeFolder) {
            let store = try open()
            // A ready store wins. Whatever sits in the old folder now is left alone.
            if try store.setupState()?.ready == true {
                return (store, .alreadyMoved)
            }
            existing = store
        }
        guard !anotherCopyIsRunning() else { throw SharedStoreError.otherCopyRunning }

        switch try readLegacy() {
        case .stub:
            // The stub is only written after a checked copy, so a store holding that copy just
            // needs marking ready. No store, or one without the copy, means it's lost.
            guard let store = existing, try store.setupState()?.hasMoveRecord == true else {
                throw SharedStoreError.storeMissing
            }
            try store.markReady()
            return (store, .finishedEarlierMove)

        case .missing:
            // No file and no backup: a new install. A backup with no file and no store means
            // something went missing, so don't paper over it with an empty log.
            guard try !hasBackup() else { throw SharedStoreError.storeMissing }
            let store = try existing ?? open()
            try store.replaceAll(with: .empty(), move: nil, ready: true)
            return (store, .startedFresh)

        case .version1(let data, let log):
            return try move(data: data, log: log, into: existing)
        }
    }

    private func move(data: Data, log: TimeLog, into existing: SharedTimeLogStore?) throws -> (store: SharedTimeLogStore, outcome: Outcome) {
        let backup = try backUp(data)
        try checkpoint(.afterBackup)

        let store = try existing ?? open()
        let record = MoveRecord(date: Date(), projects: log.projects.count, entries: log.entries.count, fileSize: data.count)
        try store.replaceAll(with: alterImport?(log) ?? log, move: record, ready: false)
        try checkpoint(.afterImport)

        // Every project and entry, every field, in the same order.
        guard try store.storedLog() == log else {
            try store.wipe()
            throw SharedStoreError.moveFailed
        }
        try checkpoint(.afterVerify)

        // The stub says the log lives in the store now, so the store must really be on disk.
        try store.flushToDisk()
        try writeStub(naming: backup)
        try checkpoint(.afterStub)

        try store.markReady()
        return (store, .moved(projects: log.projects.count, entries: log.entries.count))
    }

    // MARK: - The old folder

    private enum Legacy {
        case missing
        case stub
        case version1(Data, TimeLog)
    }

    /// What `time-log.json` holds now: nothing, the stub, or a log by today's rules.
    private func readLegacy() throws -> Legacy {
        let url = legacyURL
        guard try legacyFileExists(url) else {
            return .missing
        }
        let data: Data
        do {
            data = try Data(contentsOf: url)
        } catch {
            throw TimeLogStoreError.unreadable(String(describing: error))
        }
        if let stub = try? JSONDecoder().decode(Stub.self, from: data), stub.version == Self.stubVersion {
            return .stub
        }
        return .version1(data, try FileTimeLogStore.decode(data))
    }

    private var legacyURL: URL {
        legacyFolder.appendingPathComponent(Self.legacyFileName, isDirectory: false)
    }

    private func hasBackup() throws -> Bool {
        try legacyFileExists(legacyFolder.appendingPathComponent(Self.backupFileName(1), isDirectory: false))
    }

    /// Whether a file is in the old folder. A folder imux can't look into is an unreadable log,
    /// never a new install.
    private func legacyFileExists(_ url: URL) throws -> Bool {
        do {
            return try FileCheck.exists(url)
        } catch {
            throw TimeLogStoreError.unreadable(String(describing: error))
        }
    }

    /// Keeps `data` as a backup and returns the backup's name. A backup with the same bytes
    /// counts as done. One with other bytes is never overwritten; the next number is used.
    private func backUp(_ data: Data) throws -> String {
        var number = 1
        while true {
            let name = Self.backupFileName(number)
            let url = legacyFolder.appendingPathComponent(name, isDirectory: false)
            if try legacyFileExists(url) {
                if try Data(contentsOf: url) == data {
                    // An earlier launch may have stopped before flushing it.
                    try Durability.flush(url)
                    return name
                }
                number += 1
                continue
            }
            try data.write(to: url, options: .atomic)
            try Durability.flush(url)
            return name
        }
    }

    /// What `time-log.json` becomes after the move. Its version is newer than imux from before
    /// the move can read, so that imux says so and never writes over it.
    private struct Stub: Codable {
        var version: Int
        var movedTo: String
        var backup: String
    }

    private func writeStub(naming backup: String) throws {
        let stub = Stub(version: Self.stubVersion, movedTo: "imux shared store", backup: backup)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(stub).write(to: legacyURL, options: .atomic)
        try Durability.flush(legacyURL)
    }

    private func open() throws -> SharedTimeLogStore {
        try SharedTimeLogStore(folder: storeFolder, role: .app, onSaved: onSaved)
    }

    private func checkpoint(_ step: Step) throws {
        if crash == step { throw Crash() }
    }
}
