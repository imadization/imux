import Foundation
import ImuxCore
import SwiftData
import Synchronization

/// Which process opened the store.
public enum StoreRole: Sendable {
    /// The app. It may create the store, and it moves the old log in.
    case app
    /// The widget, or anything else that runs beside the app. It never creates the store, and
    /// it reads and writes only once the app has made the store ready.
    case widget
}

public enum SharedStoreError: Error, Equatable, Sendable {
    /// The app hasn't finished setting the store up.
    case notReady
    /// Another writer held the store for too long.
    case busy
    /// The old log says it moved, but the store it moved to isn't there.
    case storeMissing
    /// The copy in the store didn't match the old log, so nothing moved.
    case moveFailed
    /// The App Group folder can't be opened.
    case folderUnavailable
    /// The build has no signing team, so its App Group id has no team prefix. macOS only trusts
    /// a group named after the team that signed the app.
    case noSigningTeam
    /// Another copy of imux is running, so the store isn't set up yet.
    case otherCopyRunning
}

/// What moving the old log in recorded.
struct MoveRecord: Equatable, Sendable {
    var date: Date
    var projects: Int
    var entries: Int
    var fileSize: Int
}

/// How far the store is set up, for the move.
struct SetupState: Equatable, Sendable {
    var ready: Bool
    var hasMoveRecord: Bool
}

/// Tests only: places to step in, to see failed saves and racing writers handled.
struct StoreTestHooks: Sendable {
    /// Runs between reading the projects and reading the entries.
    var midRead: (@Sendable () -> Void)?
    /// Runs just before an update saves. Throwing stands in for a save that fails.
    var beforeSave: (@Sendable (ModelContext) throws -> Void)?
}

/// The time log in a SwiftData store that the app and the widget share.
///
/// Every change runs `update`: it takes a short file lock that every writer in every process
/// takes, reads the log fresh, applies the change and saves the difference in one transaction.
/// So two writers never work from stale copies, and `TimeLog`'s rules, such as at most one
/// running entry, hold across processes. Reads are cached against a generation number that
/// every saved change increments, so an unchanged store costs one small fetch.
public final class SharedTimeLogStore: TimeLogStore {
    public static let storeFileName = "time-log.store"
    public static let lockFileName = "time-log.lock"
    /// How long a writer waits for another before giving up with `busy`.
    static let lockWait: Duration = .seconds(2)

    public let folder: URL
    let role: StoreRole
    private let container: ModelContainer
    private let onSaved: @Sendable () -> Void
    private let hooks: StoreTestHooks
    private let cache = Mutex<Cached?>(nil)

    private struct Cached: Sendable {
        var generation: Int
        var log: TimeLog
    }

    /// Opens the store in `folder`. The widget role throws `notReady` rather than create a
    /// store that isn't there. `onSaved` runs after every saved change, outside the lock.
    public convenience init(folder: URL, role: StoreRole, onSaved: @escaping @Sendable () -> Void = {}) throws {
        try self.init(folder: folder, role: role, onSaved: onSaved, hooks: StoreTestHooks())
    }

    init(folder: URL, role: StoreRole, onSaved: @escaping @Sendable () -> Void, hooks: StoreTestHooks) throws {
        if role == .widget, try !Self.exists(in: folder) {
            throw SharedStoreError.notReady
        }
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let schema = Schema(versionedSchema: StoreSchemaV1.self)
        let configuration = ModelConfiguration(
            schema: schema,
            url: Self.storeURL(in: folder),
            cloudKitDatabase: .none
        )
        container = try ModelContainer(
            for: schema,
            migrationPlan: StoreMigrationPlan.self,
            configurations: configuration
        )
        self.folder = folder
        self.role = role
        self.onSaved = onSaved
        self.hooks = hooks
    }

    /// Whether a store file is in `folder`, without creating one. Throws `folderUnavailable`
    /// when the folder can't be looked into, rather than guess.
    static func exists(in folder: URL) throws -> Bool {
        do {
            return try FileCheck.exists(storeURL(in: folder))
        } catch {
            throw SharedStoreError.folderUnavailable
        }
    }

    static func storeURL(in folder: URL) -> URL {
        folder.appendingPathComponent(storeFileName, isDirectory: false)
    }

    /// Whether the app has finished setting the store up.
    public var isReady: Bool {
        get throws { try fetchState(in: newContext())?.ready == true }
    }

    public func load() throws -> TimeLog {
        let context = newContext()
        guard let state = try fetchState(in: context), state.ready else {
            throw SharedStoreError.notReady
        }
        let generation = state.generation
        if let cached = cache.withLock({ $0 }), cached.generation == generation {
            return cached.log
        }
        var log = try read(in: context, state: state).log
        var readAt = generation
        // The reads above are separate, so another process's save can land between them and
        // mix two versions of the log. Every save moves the generation, so if it moved, read
        // again holding the write lock, when nothing can save.
        if try self.generation() != generation {
            (log, readAt) = try withWriteLock { () throws -> (TimeLog, Int) in
                let context = newContext()
                guard let state = try fetchState(in: context), state.ready else {
                    throw SharedStoreError.notReady
                }
                return (try read(in: context, state: state).log, state.generation)
            }
        }
        cache.withLock { $0 = Cached(generation: readAt, log: log) }
        return log
    }

    @discardableResult
    public func update<Result>(_ change: (inout TimeLog) throws -> Result) throws -> Result {
        let (result, saved) = try withWriteLock { () throws -> (Result, Bool) in
            let context = newContext()
            guard let state = try fetchState(in: context), state.ready else {
                throw SharedStoreError.notReady
            }
            let current = try read(in: context, state: state)
            var log = current.log
            let result = try change(&log)
            guard log != current.log else { return (result, false) }
            write(log, over: current, in: context, state: state)
            state.generation += 1
            try hooks.beforeSave?(context)
            try context.save()
            // The next load reads what was saved, rather than trusting this copy.
            cache.withLock { $0 = nil }
            return (result, true)
        }
        if saved { onSaved() }
        return result
    }

    // MARK: - Setting up (the move), always inside the write lock

    /// Runs `body` while holding the lock every writer takes. Gives up with `busy` after `limit`.
    func withWriteLock<T>(waitingUpTo limit: Duration = lockWait, _ body: () throws -> T) throws -> T {
        try WriteLock.hold(in: folder, waitingUpTo: limit, body)
    }

    /// How far the store is set up, or nil when it holds nothing yet.
    func setupState() throws -> SetupState? {
        guard let state = try fetchState(in: newContext()) else { return nil }
        return SetupState(ready: state.ready, hasMoveRecord: state.movedAt != nil)
    }

    /// The generation number, for tests and the move.
    func generation() throws -> Int? {
        try fetchState(in: newContext())?.generation
    }

    /// Deletes every project and entry and marks the store not ready. The generation goes on
    /// rising, so no reader ever mistakes the new contents for what it cached before.
    func wipe() throws {
        let context = newContext()
        for record in try context.fetch(FetchDescriptor<EntryRecord>()) { context.delete(record) }
        for record in try context.fetch(FetchDescriptor<ProjectRecord>()) { context.delete(record) }
        if let state = try fetchState(in: context) {
            state.ready = false
            state.movedAt = nil
            state.movedProjects = nil
            state.movedEntries = nil
            state.movedFileSize = nil
            state.generation += 1
        }
        try context.save()
        cache.withLock { $0 = nil }
    }

    /// Replaces the whole store with `log`. Wiping and filling are two saves, so the same ids
    /// never meet in one transaction; the store isn't ready in between.
    func replaceAll(with log: TimeLog, move: MoveRecord?, ready: Bool) throws {
        // Positions follow the order a read returns, so the first update has none to rewrite.
        let log = log.normalized()
        try wipe()
        let context = newContext()
        for (position, project) in log.projects.enumerated() {
            context.insert(ProjectRecord(id: project.id, name: project.name, position: position))
        }
        for (position, entry) in log.entries.enumerated() {
            context.insert(EntryRecord(
                id: entry.id,
                projectID: entry.projectID,
                start: entry.start,
                end: entry.end,
                position: position
            ))
        }
        let state: StoreState
        if let existing = try fetchState(in: context) {
            state = existing
            state.currentProjectID = log.currentProjectID
            state.generation += 1
        } else {
            state = StoreState(currentProjectID: log.currentProjectID, generation: 1, ready: false)
            context.insert(state)
        }
        state.ready = ready
        state.movedAt = move?.date
        state.movedProjects = move?.projects
        state.movedEntries = move?.entries
        state.movedFileSize = move?.fileSize
        try context.save()
        cache.withLock { $0 = nil }
    }

    /// The whole log as stored, ready or not. For checking a move.
    func storedLog() throws -> TimeLog? {
        let context = newContext()
        guard let state = try fetchState(in: context) else { return nil }
        return try read(in: context, state: state).log
    }

    /// Pushes the store's files to the disk itself. The move does this before its stub says
    /// the log lives here now.
    func flushToDisk() throws {
        for name in [Self.storeFileName, Self.storeFileName + "-wal"] {
            let url = folder.appendingPathComponent(name, isDirectory: false)
            if try FileCheck.exists(url) { try Durability.flush(url) }
        }
    }

    func markReady() throws {
        let context = newContext()
        guard let state = try fetchState(in: context) else { throw SharedStoreError.notReady }
        state.ready = true
        state.generation += 1
        try context.save()
        cache.withLock { $0 = nil }
    }

    // MARK: - Records

    /// A log read from the store, with the records it came from, so a change can be written
    /// as a difference.
    private struct Snapshot {
        var log: TimeLog
        var projects: [UUID: ProjectRecord]
        var entries: [UUID: EntryRecord]
    }

    /// Every save is explicit, so a change that fails halfway is never saved behind our back.
    private func newContext() -> ModelContext {
        let context = ModelContext(container)
        context.autosaveEnabled = false
        return context
    }

    private func fetchState(in context: ModelContext) throws -> StoreState? {
        var descriptor = FetchDescriptor<StoreState>()
        descriptor.fetchLimit = 1
        return try context.fetch(descriptor).first
    }

    private func read(in context: ModelContext, state: StoreState) throws -> Snapshot {
        let projects = try context.fetch(FetchDescriptor<ProjectRecord>(sortBy: [SortDescriptor(\.position)]))
        hooks.midRead?()
        let entries = try context.fetch(FetchDescriptor<EntryRecord>(sortBy: [SortDescriptor(\.position)]))
        let log = TimeLog(
            projects: projects.map { Project(id: $0.id, name: $0.name) },
            entries: entries.map { TimeEntry(id: $0.id, projectID: $0.projectID, start: $0.start, end: $0.end) },
            currentProjectID: state.currentProjectID
        ).normalized()
        return Snapshot(
            log: log,
            projects: Dictionary(projects.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first }),
            entries: Dictionary(entries.map { ($0.id, $0) }, uniquingKeysWith: { first, _ in first })
        )
    }

    /// Writes only what differs between `log` and what was read: new records, changed fields,
    /// and deletions, keyed by id.
    private func write(_ log: TimeLog, over snapshot: Snapshot, in context: ModelContext, state: StoreState) {
        var keptProjects = Set<UUID>()
        for (position, project) in log.projects.enumerated() {
            keptProjects.insert(project.id)
            if let record = snapshot.projects[project.id] {
                if record.name != project.name { record.name = project.name }
                if record.position != position { record.position = position }
            } else {
                context.insert(ProjectRecord(id: project.id, name: project.name, position: position))
            }
        }
        for (id, record) in snapshot.projects where !keptProjects.contains(id) {
            context.delete(record)
        }

        var keptEntries = Set<UUID>()
        for (position, entry) in log.entries.enumerated() {
            keptEntries.insert(entry.id)
            if let record = snapshot.entries[entry.id] {
                if record.projectID != entry.projectID { record.projectID = entry.projectID }
                if record.start != entry.start { record.start = entry.start }
                if record.end != entry.end { record.end = entry.end }
                if record.position != position { record.position = position }
            } else {
                context.insert(EntryRecord(
                    id: entry.id,
                    projectID: entry.projectID,
                    start: entry.start,
                    end: entry.end,
                    position: position
                ))
            }
        }
        for (id, record) in snapshot.entries where !keptEntries.contains(id) {
            context.delete(record)
        }

        if state.currentProjectID != log.currentProjectID {
            state.currentProjectID = log.currentProjectID
        }
    }
}

/// The lock every writer takes around reading, changing and saving: a `flock` on
/// `time-log.lock` next to the store. The kernel frees it if a writer dies holding it.
enum WriteLock {
    static func hold<T>(in folder: URL, waitingUpTo limit: Duration, _ body: () throws -> T) throws -> T {
        let lock = InstanceLock(url: folder.appendingPathComponent(SharedTimeLogStore.lockFileName, isDirectory: false))
        let clock = ContinuousClock()
        let deadline = clock.now.advanced(by: limit)
        while try !lock.acquire() {
            guard clock.now < deadline else { throw SharedStoreError.busy }
            // Writers hold the lock for milliseconds, so a short nap is enough.
            usleep(5_000)
        }
        defer { lock.release() }
        return try body()
    }
}
