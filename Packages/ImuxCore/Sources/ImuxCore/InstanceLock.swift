import Foundation

/// Keeps imux to one running copy.
///
/// Copies with one bundle id share one sandbox container and one time log, and each saves
/// its whole copy of the log on every change, so two running at once would lose time. The
/// first copy takes this lock; any other finds it taken and closes before it reads the log.
///
/// It's a `flock`. The kernel releases it when the holder exits or crashes, so a crash never
/// blocks the next launch, and it decides between two copies that start at the same moment.
/// It belongs to the open file rather than the process, so two lock objects conflict even
/// within one process, which is how the tests stand in for two copies.
public final class InstanceLock {
    private let url: URL
    private var descriptor: Int32 = -1

    public init(url: URL) {
        self.url = url
    }

    deinit {
        release()
    }

    /// True when this object holds the lock, now or already; false when another holder has it.
    public func acquire() throws -> Bool {
        if descriptor >= 0 { return true }
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let fd = open(url.path(percentEncoded: false), O_RDWR | O_CREAT | O_CLOEXEC, 0o644)
        guard fd >= 0 else { throw Self.error(errno) }
        guard flock(fd, LOCK_EX | LOCK_NB) == 0 else {
            let code = errno
            close(fd)
            if code == EWOULDBLOCK { return false }
            throw Self.error(code)
        }
        descriptor = fd
        return true
    }

    /// Lets go of the lock. Safe to call when it isn't held.
    public func release() {
        guard descriptor >= 0 else { return }
        flock(descriptor, LOCK_UN)
        close(descriptor)
        descriptor = -1
    }

    /// `imux.lock` in the app's own container, where the time log lived before the shared
    /// store, so every copy with this bundle id finds the same one. Copies from before the
    /// shared store take only this lock; newer ones take it and one next to the shared store.
    public static func defaultURL() throws -> URL {
        try FileTimeLogStore.defaultURL()
            .deletingLastPathComponent()
            .appendingPathComponent("imux.lock", isDirectory: false)
    }

    /// What a copy that closes says, naming where the running copy is when that's known.
    /// An app bundle's URL is a folder, so its path can end in a slash; that goes.
    public static func alreadyRunningMessage(path: String?) -> String {
        var place = path ?? "another copy"
        while place.count > 1, place.hasSuffix("/") { place.removeLast() }
        return "imux is already running from \(place). Quit that copy first; this one has closed."
    }

    private static func error(_ code: Int32) -> POSIXError {
        POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
    }
}
