import Foundation

/// Why a timer action could not happen.
public enum TimerError: Error, Equatable, Sendable {
    case alreadyRunning
    case notRunning
    case unknownProject
}

/// Everything the built-in timer stores: projects and time entries.
///
/// All rules live here as plain value code, so they are easy to test. At most one
/// entry runs at a time, and entries stay sorted by start.
public struct TimeLog: Codable, Equatable, Sendable {
    /// Bumped when the stored format changes, so old files can be migrated.
    public static let currentVersion = 1

    public var version: Int
    public var projects: [Project]
    public var entries: [TimeEntry]
    /// The project the next start uses.
    public var currentProjectID: Project.ID

    public init(projects: [Project], entries: [TimeEntry] = [], currentProjectID: Project.ID? = nil) {
        let projects = projects.isEmpty ? [Project.general()] : projects
        self.version = Self.currentVersion
        self.projects = projects
        self.entries = entries
        self.currentProjectID = currentProjectID ?? projects[0].id
    }

    /// A fresh log with one "General" project.
    public static func empty() -> TimeLog {
        TimeLog(projects: [Project.general()])
    }

    public var running: TimeEntry? {
        entries.last(where: \.isRunning)
    }

    public var currentProject: Project? {
        projects.first { $0.id == currentProjectID }
    }

    /// Starts a new entry. Fails if one is already running.
    @discardableResult
    public mutating func start(projectID: Project.ID? = nil, at date: Date) throws(TimerError) -> TimeEntry {
        guard running == nil else { throw .alreadyRunning }
        let projectID = projectID ?? currentProjectID
        guard projects.contains(where: { $0.id == projectID }) else { throw .unknownProject }
        let entry = TimeEntry(projectID: projectID, start: date)
        entries.append(entry)
        entries.sort { $0.start < $1.start }
        currentProjectID = projectID
        return entry
    }

    /// Stops the running entry. If the clock moved back since it started,
    /// the entry ends at its start instead of getting a negative length.
    @discardableResult
    public mutating func stop(at date: Date) throws(TimerError) -> TimeEntry {
        guard let index = entries.lastIndex(where: \.isRunning) else { throw .notRunning }
        entries[index].end = max(date, entries[index].start)
        return entries[index]
    }

    /// Repairs a log read from disk: sorts entries, gives it a project if it has none,
    /// and closes any running entry that has a later entry after it, at that entry's start.
    public func normalized() -> TimeLog {
        var log = self
        if log.projects.isEmpty {
            log.projects = [Project.general()]
        }
        if !log.projects.contains(where: { $0.id == log.currentProjectID }) {
            log.currentProjectID = log.projects[0].id
        }
        log.entries.sort { $0.start < $1.start }
        for index in log.entries.indices.dropLast() where log.entries[index].isRunning {
            log.entries[index].end = log.entries[index + 1].start
        }
        return log
    }

    /// Seconds tracked inside `interval`, counting a running entry up to `now`.
    public func duration(in interval: DateInterval, now: Date) -> TimeInterval {
        entries.reduce(0) { $0 + $1.duration(in: interval, now: now) }
    }

    /// Entries that overlap `interval`.
    public func entries(in interval: DateInterval, now: Date) -> [TimeEntry] {
        entries.filter { entry in
            entry.start < interval.end && (entry.end ?? now) > interval.start
        }
    }
}

public extension Calendar {
    /// The calendar day around `date`, with the right length on daylight saving days.
    func dayInterval(containing date: Date) -> DateInterval {
        dateInterval(of: .day, for: date) ?? DateInterval(start: startOfDay(for: date), duration: 86_400)
    }
}
