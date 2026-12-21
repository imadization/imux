import Foundation

/// File checks that never mistake "can't look" for "isn't there".
enum FileCheck {
    /// Whether something is at `url`. Only "no such file" means no. Any other failure, such as
    /// a folder macOS won't let imux into, throws: taking it for a missing file would start an
    /// empty log while the real one sits unread.
    static func exists(_ url: URL) throws -> Bool {
        var info = stat()
        if stat(url.path(percentEncoded: false), &info) == 0 { return true }
        let code = errno
        if code == ENOENT { return false }
        throw POSIXError(POSIXErrorCode(rawValue: code) ?? .EIO)
    }
}

/// Makes sure a file is on the disk itself, not only in the system's cache, before the move
/// goes on to rely on it.
enum Durability {
    static func flush(_ url: URL) throws {
        let descriptor = open(url.path(percentEncoded: false), O_RDONLY)
        guard descriptor >= 0 else { throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO) }
        defer { close(descriptor) }
        // F_FULLFSYNC asks the drive to empty its own cache too. Some file systems don't
        // support it; plain fsync is the next best thing.
        if fcntl(descriptor, F_FULLFSYNC) != 0, fsync(descriptor) != 0 {
            throw POSIXError(POSIXErrorCode(rawValue: errno) ?? .EIO)
        }
        // The folder's entry for the file, so the file is findable after a power cut.
        let folder = open(url.deletingLastPathComponent().path(percentEncoded: false), O_RDONLY)
        if folder >= 0 {
            fsync(folder)
            close(folder)
        }
    }
}
