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

    @Test func updateSavesTheChange() throws {
        let url = temporaryFileURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = FileTimeLogStore(url: url)

        let entry = try store.update { try $0.start(at: date("2026-12-20 09:00")) }

        #expect(try store.load().running == entry)
    }

    @Test func aThrowingChangeSavesNothing() throws {
        let url = temporaryFileURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = FileTimeLogStore(url: url)
        try store.update { try $0.start(at: date("2026-12-20 09:00")) }
        let before = try Data(contentsOf: url)

        // The first stop works on the copy; the second throws, so neither is saved.
        #expect(throws: TimerError.notRunning) {
            try store.update { log in
                try log.stop(at: date("2026-12-20 10:00"))
                try log.stop(at: date("2026-12-20 10:00"))
            }
        }
        #expect(try Data(contentsOf: url) == before)
    }

    @Test func anUnchangedLogIsNotWritten() throws {
        let url = temporaryFileURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = FileTimeLogStore(url: url)
        try store.update { try $0.start(at: date("2026-12-20 09:00")) }
        let past = date("2026-01-01 00:00")
        try FileManager.default.setAttributes([.modificationDate: past], ofItemAtPath: url.path(percentEncoded: false))

        let running = try store.update { $0.running }

        #expect(running != nil)
        let modified = try FileManager.default.attributesOfItem(atPath: url.path(percentEncoded: false))[.modificationDate] as? Date
        #expect(modified == past)
    }

    @Test func updateReadsTheLatestLog() throws {
        let url = temporaryFileURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        // Two stores on one file stand in for two copies of imux.
        let first = FileTimeLogStore(url: url)
        let second = FileTimeLogStore(url: url)

        try first.update { try $0.start(at: date("2026-12-20 09:00")) }
        try second.update { try $0.stop(at: date("2026-12-20 10:00")) }

        let saved = try first.load()
        #expect(saved.running == nil)
        #expect(saved.entries.count == 1)
        #expect(saved.entries.first?.end == date("2026-12-20 10:00"))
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
