import AppKit
import ImuxCore

/// Makes sure only one imux runs, before anything else starts.
///
/// Copies with one bundle id (an Xcode build and the one in /Applications, say) share one
/// time log, and two running at once would lose time. The first copy keeps running; a later
/// one closes before it reads the log, saying why on standard error, which Xcode's console
/// shows. No alert: a menu bar app has nothing to bring forward, and the copy that's
/// already running carries on untouched.
enum SingleCopy {
    /// The lock this copy now holds, or nil when it runs without one: in Xcode previews, or
    /// when the lock can't be made, since running beats not running. Exits when another copy
    /// holds it.
    static func claimOrExit() -> InstanceLock? {
        if ProcessInfo.processInfo.environment["XCODE_RUNNING_FOR_PREVIEWS"] == "1" { return nil }
        guard let url = try? InstanceLock.defaultURL() else { return nil }
        let lock = InstanceLock(url: url)
        do {
            if try lock.acquire() { return lock }
        } catch {
            return nil
        }
        let message = InstanceLock.alreadyRunningMessage(path: otherCopyPath())
        try? FileHandle.standardError.write(contentsOf: Data((message + "\n").utf8))
        exit(0)
    }

    /// Where the copy that holds the lock lives, if macOS lists it.
    private static func otherCopyPath() -> String? {
        NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
            .first { $0 != NSRunningApplication.current }?
            .bundleURL?
            .path(percentEncoded: false)
    }
}
