import Foundation
import Testing
@testable import ImuxCore

@Suite("File store")
struct FileTimeLogStoreTests {
    @Test func missingFileIsAFreshLog() throws {
        let store = FileTimeLogStore(url: temporaryFileURL())
        let log = try store.load()
        #expect(log.entries.isEmpty)
        #expect(log.projects.count == 1)
    }

    @Test func savedLogReadsBackTheSame() throws {
        let url = temporaryFileURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = FileTimeLogStore(url: url)

        var log = TimeLog.empty()
        try log.start(at: Date(timeIntervalSinceReferenceDate: 788_000_000.25))
        try log.stop(at: Date(timeIntervalSinceReferenceDate: 788_003_600.75))
        try log.start(at: Date(timeIntervalSinceReferenceDate: 788_010_000.5))
        try store.save(log)

        #expect(try store.load() == log)
    }

    @Test func newerFileIsLeftAlone() throws {
        let url = temporaryFileURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = Data(#"{"version": 99, "somethingNew": true}"#.utf8)
        try original.write(to: url)

        #expect(throws: TimeLogStoreError.newerVersion(99)) {
            try FileTimeLogStore(url: url).load()
        }
        #expect(try Data(contentsOf: url) == original)
    }

    @Test func brokenFileIsLeftAlone() throws {
        let url = temporaryFileURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let original = Data("not json".utf8)
        try original.write(to: url)

        #expect(throws: TimeLogStoreError.self) {
            try FileTimeLogStore(url: url).load()
        }
        #expect(try Data(contentsOf: url) == original)
    }
}
