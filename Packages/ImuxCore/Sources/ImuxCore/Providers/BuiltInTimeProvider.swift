import Foundation

/// The timer that ships with imux. No account or network needed.
///
/// It keeps no copy of the log: every read asks the store, and every change goes through the
/// store's `update`, which saves before the change counts. So a change the widget made is
/// seen at once, and a failed save leaves the log, and what the app shows, as it was.
public actor BuiltInTimeProvider: TimeProvider {
    public static let id = "builtin"
    public nonisolated let displayName = "imux timer"

    private let store: any TimeLogStore
    private let clock: any WallClock

    /// Fails when the stored log can't be read, so the app can say so at launch.
    public init(store: any TimeLogStore, clock: any WallClock = SystemWallClock()) throws {
        self.store = store
        self.clock = clock
        _ = try store.load()
    }

    public func projects() throws -> [Project] {
        try store.load().projects
    }

    public func currentProjectID() throws -> Project.ID? {
        try store.load().currentProjectID
    }

    public func runningEntry() throws -> TimeEntry? {
        try store.load().running
    }

    public func entries(in interval: DateInterval) throws -> [TimeEntry] {
        try store.load().entries(in: interval, now: clock.now())
    }

    @discardableResult
    public func start(projectID: Project.ID?, at date: Date) throws -> TimeEntry {
        try store.update { try $0.start(projectID: projectID, at: date) }
    }

    @discardableResult
    public func stop(at date: Date) throws -> TimeEntry {
        try store.update { try $0.stop(at: date) }
    }

    public func addProject(named name: String) throws -> Project {
        try store.update { try $0.addProject(named: name) }
    }

    @discardableResult
    public func switchProject(to projectID: Project.ID, at date: Date) throws -> TimeEntry? {
        try store.update { try $0.switchProject(to: projectID, at: date) }
    }
}
