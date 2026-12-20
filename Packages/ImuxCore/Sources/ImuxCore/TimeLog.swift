import Foundation

/// Why a timer action could not happen.
public enum TimerError: Error, Equatable, Sendable {
    case alreadyRunning
    case notRunning
    case unknownProject
    case emptyProjectName
    case duplicateProjectName
}

/// Everything the built-in timer stores: projects and time entries.
///
/// All rules live here as plain value code, so they are easy to test. At most one
/// entry runs at a time, and entries stay sorted by start, with a running entry after
/// a finished one that starts at the same moment.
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
        entries.sort(by: Self.inOrder)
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

    /// Adds a project. Spaces around the name are dropped. Fails if the name is blank or
    /// another project has it, ignoring case. The current project stays as it is.
    @discardableResult
    public mutating func addProject(named name: String) throws(TimerError) -> Project {
        let name = name.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !name.isEmpty else { throw .emptyProjectName }
        guard !projects.contains(where: { $0.name.caseInsensitiveCompare(name) == .orderedSame }) else {
            throw .duplicateProjectName
        }
        let project = Project(name: name)
        projects.append(project)
        return project
    }

    /// Makes `projectID` the current project. If the timer is running on another project,
    /// that entry ends and a new one starts at the same moment, so no time is lost or
    /// counted twice. Returns the running entry afterwards, if there is one.
    @discardableResult
    public mutating func switchProject(to projectID: Project.ID, at date: Date) throws(TimerError) -> TimeEntry? {
        guard projects.contains(where: { $0.id == projectID }) else { throw .unknownProject }
        guard let running, running.projectID != projectID else {
            currentProjectID = projectID
            return running
        }
        let ended = try stop(at: date)
        // If the clock moved back, the next entry starts where this one ended.
        return try start(projectID: projectID, at: ended.end ?? date)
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
        log.entries.sort(by: Self.inOrder)
        for index in log.entries.indices.dropLast() where log.entries[index].isRunning {
            log.entries[index].end = log.entries[index + 1].start
        }
        return log
    }

    /// Sorts by start. When two entries start at the same moment (a project switch right
    /// after a start, or after the clock moved back), the finished one goes first, so the
    /// repair above never closes the entry that is still running.
    private static func inOrder(_ first: TimeEntry, _ second: TimeEntry) -> Bool {
        if first.start != second.start { return first.start < second.start }
        return !first.isRunning && second.isRunning
    }

    /// Seconds tracked inside `interval`, counting a running entry up to `now`.
    public func duration(in interval: DateInterval, now: Date) -> TimeInterval {
        entries.reduce(0) { $0 + $1.duration(in: interval, now: now) }
    }

    /// Entries that overlap `interval`.
    public func entries(in interval: DateInterval, now: Date) -> [TimeEntry] {
        entries.filter { $0.overlaps(interval, now: now) }
    }
}

public extension Calendar {
    /// The calendar day around `date`, with the right length on daylight saving days.
    func dayInterval(containing date: Date) -> DateInterval {
        dateInterval(of: .day, for: date) ?? DateInterval(start: startOfDay(for: date), duration: 86_400)
    }

    /// The week around `date`. It starts on `firstWeekday`, which follows the Mac's settings.
    func weekInterval(containing date: Date) -> DateInterval {
        dateInterval(of: .weekOfYear, for: date) ?? dayInterval(containing: date)
    }
}
