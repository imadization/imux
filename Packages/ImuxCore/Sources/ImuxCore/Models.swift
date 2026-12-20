import Foundation

/// Something the user tracks time against, such as a client or a repo.
public struct Project: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var name: String

    public init(id: UUID = UUID(), name: String) {
        self.id = id
        self.name = name
    }

    /// The project every new install starts with.
    public static func general() -> Project {
        Project(name: "General")
    }
}

/// One block of tracked time.
///
/// imux stores the start and end of each block, never a running counter, so time
/// survives sleep, restarts, crashes and clock changes. A block with no `end` is running.
public struct TimeEntry: Codable, Hashable, Identifiable, Sendable {
    public var id: UUID
    public var projectID: Project.ID
    public var start: Date
    public var end: Date?

    public init(id: UUID = UUID(), projectID: Project.ID, start: Date, end: Date? = nil) {
        self.id = id
        self.projectID = projectID
        self.start = start
        self.end = end
    }

    public var isRunning: Bool { end == nil }

    /// Seconds tracked so far. A running entry counts up to `now`.
    public func duration(now: Date) -> TimeInterval {
        max(0, (end ?? now).timeIntervalSince(start))
    }

    /// Whether any of this entry falls inside `interval`. A running entry reaches to `now`.
    public func overlaps(_ interval: DateInterval, now: Date) -> Bool {
        start < interval.end && (end ?? now) > interval.start
    }

    /// Seconds of this entry that fall inside `interval`.
    public func duration(in interval: DateInterval, now: Date) -> TimeInterval {
        let entryEnd = end ?? now
        let lower = max(start, interval.start)
        let upper = min(entryEnd, interval.end)
        return max(0, upper.timeIntervalSince(lower))
    }
}
