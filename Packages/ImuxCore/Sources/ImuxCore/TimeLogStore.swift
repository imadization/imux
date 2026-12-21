import Foundation

/// Reads and changes the built-in timer's log.
///
/// Every change goes through `update`, which reads the latest log, applies the change and
/// saves the result as one step. When another writer (the widget, say) saved in between,
/// the change is applied to its log rather than over it, so neither loses time.
public protocol TimeLogStore: Sendable {
    /// The log as stored now.
    func load() throws -> TimeLog
    /// Reads the latest log, lets `change` edit it and saves the result. If `change` throws or
    /// the save fails, nothing is saved. A change that leaves the log as it was isn't written.
    @discardableResult
    func update<Result>(_ change: (inout TimeLog) throws -> Result) throws -> Result
}

public enum TimeLogStoreError: Error, Equatable, Sendable {
    /// The file was written by a newer imux. It is left as it is.
    case newerVersion(Int)
    /// The file exists but can't be read. It is left as it is, so no time is lost.
    case unreadable(String)
}

/// Keeps the log as one JSON file, written atomically.
///
/// A missing file means a fresh install. A file that can't be read is never overwritten.
/// It has no lock between processes, so it suits one writer: it reads the log from before
/// the shared store, and tests use it.
public struct FileTimeLogStore: TimeLogStore {
    public let url: URL

    public init(url: URL) {
        self.url = url
    }

    /// `Application Support/imux/time-log.json`. Under the App Sandbox this is inside the app's container.
    public static func defaultURL(fileManager: FileManager = .default) throws -> URL {
        let support = try fileManager.url(
            for: .applicationSupportDirectory,
            in: .userDomainMask,
            appropriateFor: nil,
            create: true
        )
        return support
            .appendingPathComponent("imux", isDirectory: true)
            .appendingPathComponent("time-log.json", isDirectory: false)
    }

    public func load() throws -> TimeLog {
        guard FileManager.default.fileExists(atPath: url.path) else {
            return .empty()
        }
        return try Self.decode(Data(contentsOf: url))
    }

    /// Reads a log from the bytes of a `time-log.json` file, by the same rules as `load()`:
    /// a newer version or a file that isn't a log throws, and the log comes back normalized.
    public static func decode(_ data: Data) throws -> TimeLog {
        let header: VersionHeader
        do {
            header = try JSONDecoder().decode(VersionHeader.self, from: data)
        } catch {
            throw TimeLogStoreError.unreadable(String(describing: error))
        }
        guard header.version <= TimeLog.currentVersion else {
            throw TimeLogStoreError.newerVersion(header.version)
        }
        do {
            return try JSONDecoder().decode(TimeLog.self, from: data).normalized()
        } catch {
            throw TimeLogStoreError.unreadable(String(describing: error))
        }
    }

    @discardableResult
    public func update<Result>(_ change: (inout TimeLog) throws -> Result) throws -> Result {
        var log = try load()
        let before = log
        let result = try change(&log)
        if log != before {
            try save(log)
        }
        return result
    }

    /// Writes the whole log, replacing the file atomically.
    public func save(_ log: TimeLog) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(),
            withIntermediateDirectories: true
        )
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(log).write(to: url, options: .atomic)
    }

    private struct VersionHeader: Decodable {
        var version: Int
    }
}

/// Keeps the log in memory. For tests and previews.
public final class InMemoryTimeLogStore: TimeLogStore, @unchecked Sendable {
    private let lock = NSLock()
    private var stored: TimeLog
    /// When set, an update that changes the log throws this error instead of saving.
    /// Used to test failed writes.
    public var failSaves: (any Error)? {
        get { lock.withLock { _failSaves } }
        set { lock.withLock { _failSaves = newValue } }
    }
    private var _failSaves: (any Error)?
    /// When set, `load` throws this error. Used to test failed reads.
    public var failLoads: (any Error)? {
        get { lock.withLock { _failLoads } }
        set { lock.withLock { _failLoads = newValue } }
    }
    private var _failLoads: (any Error)?

    public init(_ log: TimeLog = .empty()) {
        stored = log
    }

    public func load() throws -> TimeLog {
        try lock.withLock { () throws -> TimeLog in
            if let error = _failLoads { throw error }
            return stored
        }
    }

    @discardableResult
    public func update<Result>(_ change: (inout TimeLog) throws -> Result) throws -> Result {
        try lock.withLock { () throws -> Result in
            var log = stored
            let result = try change(&log)
            if log != stored {
                if let error = _failSaves { throw error }
                stored = log
            }
            return result
        }
    }
}
