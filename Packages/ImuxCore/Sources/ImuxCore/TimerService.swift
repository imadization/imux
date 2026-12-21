import Foundation
import Observation

/// The timer state the app's views read: one main clock, mirrored on the main actor.
///
/// Views never compute time themselves. They read `running` and `todayTotal(now:)`
/// and call `start()`, `stop()`, `toggle()`, `switchProject(to:)` or `addProject(named:)`.
@MainActor
@Observable
public final class TimerService {
    public private(set) var running: TimeEntry?
    public private(set) var projects: [Project] = []
    public private(set) var currentProjectID: Project.ID?
    /// A short message when the last action failed, for the panel to show.
    public private(set) var lastError: String?
    /// True while a start or stop is being saved, so a double click can't start twice.
    public private(set) var isBusy = false
    /// True when nothing is tracked yet this week, as of the last refresh.
    public private(set) var isNewWeek = false

    private var todayEntries: [TimeEntry] = []
    private var todayInterval: DateInterval

    private let provider: any TimeProvider
    private let clock: any WallClock
    private let calendar: Calendar

    public init(provider: any TimeProvider, clock: any WallClock = SystemWallClock(), calendar: Calendar = .current) {
        self.provider = provider
        self.clock = clock
        self.calendar = calendar
        self.todayInterval = calendar.dayInterval(containing: clock.now())
    }

    public var isRunning: Bool { running != nil }

    /// Whether a project pick suits the panel: a week with nothing tracked yet and more
    /// than one project. It only opens the list; Start still resumes the last project.
    public var suggestsProjectPick: Bool { isNewWeek && projects.count > 1 }

    public var currentProject: Project? {
        projects.first { $0.id == currentProjectID }
    }

    /// Seconds tracked today, including the running entry up to `now`.
    public func todayTotal(now: Date) -> TimeInterval {
        total(now: now) { _ in true }
    }

    /// Seconds tracked today on one project, including the running entry up to `now`.
    public func todayTotal(for projectID: Project.ID, now: Date) -> TimeInterval {
        total(now: now) { $0.projectID == projectID }
    }

    private func total(now: Date, of included: (TimeEntry) -> Bool) -> TimeInterval {
        let day = calendar.dayInterval(containing: now)
        var entries = todayEntries
        if let running, !entries.contains(where: { $0.id == running.id }) {
            entries.append(running)
        }
        return entries.filter(included).reduce(0) { $0 + $1.duration(in: day, now: now) }
    }

    /// Reads the current state from the provider.
    public func refresh() async {
        do {
            let now = clock.now()
            todayInterval = calendar.dayInterval(containing: now)
            projects = try await provider.projects()
            currentProjectID = try await provider.currentProjectID()
            running = try await provider.runningEntry()
            // One read for the whole week; today is the part of it that overlaps today.
            let weekEntries = try await provider.entries(in: calendar.weekInterval(containing: now))
            todayEntries = weekEntries.filter { $0.overlaps(todayInterval, now: now) }
            isNewWeek = weekEntries.isEmpty
            lastError = nil
        } catch {
            lastError = Self.message(for: error, reading: true)
        }
    }

    public func start() async {
        await perform { provider, now in
            _ = try await provider.start(projectID: nil, at: now)
        }
    }

    public func stop() async {
        await perform { provider, now in
            _ = try await provider.stop(at: now)
        }
    }

    /// Makes `projectID` the current project. A running timer carries on in a new
    /// entry for that project from now.
    public func switchProject(to projectID: Project.ID) async {
        guard projectID != currentProjectID else { return }
        await perform { provider, now in
            _ = try await provider.switchProject(to: projectID, at: now)
        }
    }

    /// Adds a project and switches to it. Returns false, with `lastError` set, if it couldn't.
    @discardableResult
    public func addProject(named name: String) async -> Bool {
        await perform { provider, now in
            let project = try await provider.addProject(named: name)
            _ = try await provider.switchProject(to: project.id, at: now)
        }
    }

    public func toggle() async {
        if isRunning {
            await stop()
        } else {
            await start()
        }
    }

    @discardableResult
    private func perform(_ action: (any TimeProvider, Date) async throws -> Void) async -> Bool {
        guard !isBusy else { return false }
        isBusy = true
        defer { isBusy = false }
        do {
            try await action(provider, clock.now())
            await refresh()
            return true
        } catch {
            lastError = Self.message(for: error)
            await refresh()
            lastError = Self.message(for: error)
            return false
        }
    }

    /// What the panel says when an action, or with `reading`, a refresh, failed.
    public nonisolated static func message(for error: any Error, reading: Bool = false) -> String {
        if let error = error as? TimerError {
            switch error {
            case .alreadyRunning: return "The timer is already running."
            case .notRunning: return "The timer isn't running."
            case .unknownProject: return "That project no longer exists."
            case .emptyProjectName: return "Give the project a name."
            case .duplicateProjectName: return "There's already a project with that name."
            }
        }
        if let error = error as? TimeLogStoreError {
            switch error {
            case .newerVersion: return "Your time log was saved by a newer imux. Update imux to open it."
            case .unreadable: return "imux couldn't read your time log. The file is untouched."
            }
        }
        if reading {
            return "imux couldn't read your time log. Nothing was changed."
        }
        return "imux couldn't save that change. Your time log is unchanged."
    }
}
