import Foundation

/// Reads and writes the built-in timer's log.
public protocol TimeLogStore: Sendable {
    func load() throws -> TimeLog
    func save(_ log: TimeLog) throws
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
        let data = try Data(contentsOf: url)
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
    /// When set, `save` throws this error. Used to test failed writes.
    public var failSaves: (any Error)? {
        get { lock.withLock { _failSaves } }
        set { lock.withLock { _failSaves = newValue } }
    }
    private var _failSaves: (any Error)?

    public init(_ log: TimeLog = .empty()) {
        stored = log
    }

    public func load() throws -> TimeLog {
        lock.withLock { stored }
    }

    public func save(_ log: TimeLog) throws {
        try lock.withLock {
            if let error = _failSaves { throw error }
            stored = log
        }
    }
}
