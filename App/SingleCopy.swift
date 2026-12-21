import AppKit
import ImuxCore
import ImuxStore

/// Makes sure only one imux runs, before anything else starts.
///
/// Copies with one bundle id (an Xcode build and the one in /Applications, say) share one
/// time log. The first copy keeps running; a later one closes before it reads the log, saying
/// why on standard error, which Xcode's console shows. No alert: a menu bar app has nothing to
/// bring forward, and the copy that's already running carries on untouched.
enum SingleCopy {
    /// The locks this copy now holds. Exits when another copy holds one of them.
    ///
    /// There are two. The old one, in imux's own container, comes first: copies from before
    /// the shared store only know that one, so none of them can run beside this copy. The
    /// other sits next to the shared store. Xcode previews take neither, and a lock that can't
    /// be made is skipped, since running beats not running.
    static func claimOrExit() -> [InstanceLock] {
        if RunContext.isPreview(ProcessInfo.processInfo.environment) { return [] }
        var held: [InstanceLock] = []
        for url in lockURLs() {
            let lock = InstanceLock(url: url)
            do {
                if try lock.acquire() {
                    held.append(lock)
                    continue
                }
            } catch {
                continue
            }
            let message = InstanceLock.alreadyRunningMessage(path: otherCopyPath())
            try? FileHandle.standardError.write(contentsOf: Data((message + "\n").utf8))
            exit(0)
        }
        return held
    }

    private static func lockURLs() -> [URL] {
        var urls: [URL] = []
        if let legacy = try? InstanceLock.defaultURL() {
            urls.append(legacy)
        }
        if let group = try? StoreLocation.groupIdentifier(),
           let folder = try? StoreLocation.sharedFolder(groupIdentifier: group) {
            urls.append(StoreLocation.instanceLockURL(inSharedFolder: folder))
        }
        return urls
    }

    /// Whether macOS lists another copy with this bundle id. A copy from before the instance
    /// lock takes no lock, so the move to the shared store asks this before it starts.
    static func anotherCopyIsRunning() -> Bool {
        NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
            .contains { $0 != NSRunningApplication.current }
    }

    /// Where the copy that holds the lock lives, if macOS lists it.
    private static func otherCopyPath() -> String? {
        NSRunningApplication.runningApplications(withBundleIdentifier: Bundle.main.bundleIdentifier ?? "")
            .first { $0 != NSRunningApplication.current }?
            .bundleURL?
            .path(percentEncoded: false)
    }
}
