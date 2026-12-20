import Foundation
@testable import ImuxCore

/// A clock tests can set and move.
final class TestClock: WallClock, @unchecked Sendable {
    private let lock = NSLock()
    private var current: Date

    init(_ date: Date) { current = date }

    func now() -> Date { lock.withLock { current } }

    func advance(by seconds: TimeInterval) {
        lock.withLock { current = current.addingTimeInterval(seconds) }
    }

    func set(_ date: Date) {
        lock.withLock { current = date }
    }
}

struct SaveFailed: Error {}

/// A calendar in a fixed time zone, so day boundaries don't depend on the machine running the tests.
func calendar(_ zone: String) -> Calendar {
    var calendar = Calendar(identifier: .gregorian)
    calendar.timeZone = TimeZone(identifier: zone)!
    return calendar
}

/// A date from parts in a time zone, like `date("2026-12-20 09:30", in: "Asia/Dhaka")`.
func date(_ text: String, in zone: String = "UTC") -> Date {
    let formatter = DateFormatter()
    formatter.locale = Locale(identifier: "en_US_POSIX")
    formatter.timeZone = TimeZone(identifier: zone)
    formatter.dateFormat = "yyyy-MM-dd HH:mm:ss"
    let full = text.count == 16 ? text + ":00" : text
    return formatter.date(from: full)!
}

func temporaryFileURL() -> URL {
    FileManager.default.temporaryDirectory
        .appendingPathComponent("imux-tests-\(UUID().uuidString)", isDirectory: true)
        .appendingPathComponent("time-log.json")
}
