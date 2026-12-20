import Foundation
import Testing
@testable import ImuxCore

@Suite("Time log rules")
struct TimeLogTests {
    let nine = date("2026-12-20 09:00")

    @Test func newLogHasOneProject() {
        let log = TimeLog.empty()
        #expect(log.projects.count == 1)
        #expect(log.currentProject?.name == "General")
        #expect(log.running == nil)
    }

    @Test func startOpensAnEntryForTheCurrentProject() throws {
        var log = TimeLog.empty()
        let entry = try log.start(at: nine)
        #expect(entry.start == nine)
        #expect(entry.end == nil)
        #expect(entry.projectID == log.currentProjectID)
        #expect(log.running == entry)
    }

    @Test func startWhileRunningFails() throws {
        var log = TimeLog.empty()
        try log.start(at: nine)
        #expect(throws: TimerError.alreadyRunning) {
            try log.start(at: nine.addingTimeInterval(60))
        }
        #expect(log.entries.count == 1)
    }

    @Test func startWithUnknownProjectFails() {
        var log = TimeLog.empty()
        #expect(throws: TimerError.unknownProject) {
            try log.start(projectID: UUID(), at: nine)
        }
        #expect(log.entries.isEmpty)
    }

    @Test func stopClosesTheRunningEntry() throws {
        var log = TimeLog.empty()
        try log.start(at: nine)
        let stopped = try log.stop(at: nine.addingTimeInterval(5400))
        #expect(stopped.end == nine.addingTimeInterval(5400))
        #expect(log.running == nil)
        #expect(stopped.duration(now: .distantFuture) == 5400)
    }

    @Test func stopWhenStoppedFails() {
        var log = TimeLog.empty()
        #expect(throws: TimerError.notRunning) {
            try log.stop(at: nine)
        }
    }

    @Test func stopBeforeStartNeverGoesNegative() throws {
        // The Mac's clock was set back while the timer ran.
        var log = TimeLog.empty()
        try log.start(at: nine)
        let stopped = try log.stop(at: nine.addingTimeInterval(-600))
        #expect(stopped.end == nine)
        #expect(stopped.duration(now: nine) == 0)
    }

    @Test func runningEntryCountsUpToNow() throws {
        var log = TimeLog.empty()
        try log.start(at: nine)
        let day = calendar("UTC").dayInterval(containing: nine)
        #expect(log.duration(in: day, now: nine.addingTimeInterval(125)) == 125)
    }

    @Test func normalizeClosesStrayRunningEntries() {
        let project = Project.general()
        let first = TimeEntry(projectID: project.id, start: nine)
        let second = TimeEntry(projectID: project.id, start: nine.addingTimeInterval(3600))
        let log = TimeLog(projects: [project], entries: [second, first]).normalized()
        #expect(log.entries.map(\.id) == [first.id, second.id])
        #expect(log.entries[0].end == second.start)
        #expect(log.running?.id == second.id)
    }

    @Test func normalizeFixesAMissingCurrentProject() {
        var log = TimeLog.empty()
        log.currentProjectID = UUID()
        #expect(log.normalized().currentProjectID == log.projects[0].id)
    }

    @Test func timeIsSplitAtMidnight() throws {
        let zone = "Asia/Dhaka"
        let cal = calendar(zone)
        var log = TimeLog.empty()
        try log.start(at: date("2026-12-20 23:30", in: zone))
        try log.stop(at: date("2026-12-21 01:15", in: zone))

        let sunday = cal.dayInterval(containing: date("2026-12-20 12:00", in: zone))
        let monday = cal.dayInterval(containing: date("2026-12-21 12:00", in: zone))
        #expect(log.duration(in: sunday, now: .distantFuture) == 30 * 60)
        #expect(log.duration(in: monday, now: .distantFuture) == 75 * 60)
    }

    @Test func daylightSavingDayIsShorter() throws {
        // Clocks in London went forward on 29 March 2026, so that day has 23 hours.
        let zone = "Europe/London"
        let cal = calendar(zone)
        let day = cal.dayInterval(containing: date("2026-03-29 12:00", in: zone))
        #expect(day.duration == 23 * 3600)

        var log = TimeLog.empty()
        try log.start(at: date("2026-03-29 00:30", in: zone))
        try log.stop(at: date("2026-03-29 03:30", in: zone))
        // 00:30 to 03:30 on the wall clock is only 2 hours that night.
        #expect(log.duration(in: day, now: .distantFuture) == 2 * 3600)
    }

    @Test func entriesInIntervalIncludesOverlaps() throws {
        var log = TimeLog.empty()
        try log.start(at: date("2026-12-19 23:00"))
        try log.stop(at: date("2026-12-20 00:30"))
        try log.start(at: date("2026-12-21 08:00"))
        try log.stop(at: date("2026-12-21 09:00"))
        let day = calendar("UTC").dayInterval(containing: date("2026-12-20 12:00"))
        #expect(log.entries(in: day, now: .distantFuture).count == 1)
    }
}
