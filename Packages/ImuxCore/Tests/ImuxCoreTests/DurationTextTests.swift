import Foundation
import Testing
@testable import ImuxCore

@Suite("Duration text")
struct DurationTextTests {
    @Test(arguments: [
        (0.0, "0:00"), (59.9, "0:00"), (300, "0:05"), (8040, "2:14"), (43_380, "12:03"), (-5, "0:00"),
    ])
    func hoursMinutes(seconds: Double, text: String) {
        #expect(DurationText.hoursMinutes(seconds) == text)
    }

    @Test(arguments: [(0.0, "0h 00m"), (59.9, "0h 00m"), (300, "0h 05m"), (18_720, "5h 12m"), (360_000, "100h 00m")])
    func short(seconds: Double, text: String) {
        #expect(DurationText.short(seconds) == text)
    }

    @Test(arguments: [(7.0, "0:00:07"), (8049, "2:14:09"), (360_000, "100:00:00")])
    func clock(seconds: Double, text: String) {
        #expect(DurationText.clock(seconds) == text)
    }

    @Test(arguments: [
        (30.0, "less than a minute"), (60, "1 minute"), (3600, "1 hour"), (8040, "2 hours 14 minutes"),
    ])
    func spoken(seconds: Double, text: String) {
        #expect(DurationText.spoken(seconds) == text)
    }

    @Test func nextMinuteBoundaryFollowsTheStart() {
        let start = Date(timeIntervalSinceReferenceDate: 1000)
        #expect(DurationText.nextMinuteBoundary(after: start, start: start) == start.addingTimeInterval(60))
        #expect(DurationText.nextMinuteBoundary(after: start.addingTimeInterval(61), start: start) == start.addingTimeInterval(120))
    }

    @Test func notANumberIsZero() {
        #expect(DurationText.clock(.nan) == "0:00:00")
    }
}
