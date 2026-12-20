import Foundation

/// The timer that ships with imux. No account or network needed.
///
/// Every change is written to the store before it counts. If the write fails, the change
/// is undone and the error is passed on, so what the app shows always matches the disk.
public actor BuiltInTimeProvider: TimeProvider {
    public static let id = "builtin"
    public nonisolated let displayName = "imux timer"

    private let store: any TimeLogStore
    private let clock: any WallClock
    private var log: TimeLog

    public init(store: any TimeLogStore, clock: any WallClock = SystemWallClock()) throws {
        self.store = store
        self.clock = clock
        self.log = try store.load().normalized()
    }

    public func projects() -> [Project] {
        log.projects
    }

    public func currentProjectID() -> Project.ID? {
        log.currentProjectID
    }

    public func runningEntry() -> TimeEntry? {
        log.running
    }

    public func entries(in interval: DateInterval) -> [TimeEntry] {
        log.entries(in: interval, now: clock.now())
    }

    @discardableResult
    public func start(projectID: Project.ID?, at date: Date) throws -> TimeEntry {
        var next = log
        let entry = try next.start(projectID: projectID, at: date)
        try commit(next)
        return entry
    }

    @discardableResult
    public func stop(at date: Date) throws -> TimeEntry {
        var next = log
        let entry = try next.stop(at: date)
        try commit(next)
        return entry
    }

    public func addProject(named name: String) throws -> Project {
        var next = log
        let project = try next.addProject(named: name)
        try commit(next)
        return project
    }

    @discardableResult
    public func switchProject(to projectID: Project.ID, at date: Date) throws -> TimeEntry? {
        var next = log
        let running = try next.switchProject(to: projectID, at: date)
        if next != log {
            try commit(next)
        }
        return running
    }

    private func commit(_ next: TimeLog) throws {
        try store.save(next)
        log = next
    }
}
