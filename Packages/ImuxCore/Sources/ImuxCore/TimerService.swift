import Foundation
import Observation

/// The timer state the app's views read: one main clock, mirrored on the main actor.
///
/// Views never compute time themselves. They read `running` and `todayTotal(now:)`
/// and call `start()`, `stop()` or `toggle()`.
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

    public var currentProject: Project? {
        projects.first { $0.id == currentProjectID }
    }

    /// Seconds tracked today, including the running entry up to `now`.
    public func todayTotal(now: Date) -> TimeInterval {
        let day = calendar.dayInterval(containing: now)
        var entries = todayEntries
        if let running, !entries.contains(where: { $0.id == running.id }) {
            entries.append(running)
        }
        return entries.reduce(0) { $0 + $1.duration(in: day, now: now) }
    }

    /// Reads the current state from the provider.
    public func refresh() async {
        do {
            let now = clock.now()
            todayInterval = calendar.dayInterval(containing: now)
            projects = try await provider.projects()
            currentProjectID = try await provider.currentProjectID()
            running = try await provider.runningEntry()
            todayEntries = try await provider.entries(in: todayInterval)
            lastError = nil
        } catch {
            lastError = Self.message(for: error)
        }
    }

    public func start() async {
        await perform { provider, now in
            try await provider.start(projectID: nil, at: now)
        }
    }

    public func stop() async {
        await perform { provider, now in
            try await provider.stop(at: now)
        }
    }

    public func toggle() async {
        if isRunning {
            await stop()
        } else {
            await start()
        }
    }

    private func perform(_ action: (any TimeProvider, Date) async throws -> TimeEntry) async {
        guard !isBusy else { return }
        isBusy = true
        defer { isBusy = false }
        do {
            _ = try await action(provider, clock.now())
            await refresh()
        } catch {
            lastError = Self.message(for: error)
            await refresh()
            lastError = Self.message(for: error)
        }
    }

    public nonisolated static func message(for error: any Error) -> String {
        if let error = error as? TimerError {
            switch error {
            case .alreadyRunning: return "The timer is already running."
            case .notRunning: return "The timer isn't running."
            case .unknownProject: return "That project no longer exists."
            }
        }
        if let error = error as? TimeLogStoreError {
            switch error {
            case .newerVersion: return "Your time log was saved by a newer imux. Update imux to open it."
            case .unreadable: return "imux couldn't read your time log. The file is untouched."
            }
        }
        return "imux couldn't save that change. Your time log is unchanged."
    }
}
