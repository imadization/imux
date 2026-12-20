import Foundation

/// How imux writes lengths of time. Every number uses whole seconds, rounded down.
public enum DurationText {
    /// Hours and minutes for the menu bar: "0:05", "2:14", "12:03".
    public static func hoursMinutes(_ seconds: TimeInterval) -> String {
        let total = wholeSeconds(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        return "\(hours):\(pad(minutes))"
    }

    /// Hours and minutes with units, for project rows and totals: "0h 05m", "5h 12m".
    public static func short(_ seconds: TimeInterval) -> String {
        let total = wholeSeconds(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        return "\(hours)h \(pad(minutes))m"
    }

    /// A full clock: "0:00:07", "2:14:09".
    public static func clock(_ seconds: TimeInterval) -> String {
        let total = wholeSeconds(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        let secs = total % 60
        return "\(hours):\(pad(minutes)):\(pad(secs))"
    }

    /// Words for VoiceOver: "2 hours 14 minutes", "1 minute", "less than a minute".
    public static func spoken(_ seconds: TimeInterval) -> String {
        let total = wholeSeconds(seconds)
        let hours = total / 3600
        let minutes = (total % 3600) / 60
        var parts: [String] = []
        if hours > 0 { parts.append(hours == 1 ? "1 hour" : "\(hours) hours") }
        if minutes > 0 { parts.append(minutes == 1 ? "1 minute" : "\(minutes) minutes") }
        return parts.isEmpty ? "less than a minute" : parts.joined(separator: " ")
    }

    /// When the hours-and-minutes text next changes for a timer that started at `start`.
    public static func nextMinuteBoundary(after now: Date, start: Date) -> Date {
        let elapsed = max(0, now.timeIntervalSince(start))
        let nextMinute = (elapsed / 60).rounded(.down) + 1
        return start.addingTimeInterval(nextMinute * 60)
    }

    private static func wholeSeconds(_ seconds: TimeInterval) -> Int {
        guard seconds.isFinite, seconds > 0 else { return 0 }
        return Int(seconds.rounded(.down))
    }

    private static func pad(_ value: Int) -> String {
        value < 10 ? "0\(value)" : "\(value)"
    }
}
