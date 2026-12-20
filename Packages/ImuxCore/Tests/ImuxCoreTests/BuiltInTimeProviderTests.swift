import Foundation
import Testing
@testable import ImuxCore

@Suite("Built-in timer")
struct BuiltInTimeProviderTests {
    @Test func runningTimerSurvivesARestart() async throws {
        let store = InMemoryTimeLogStore()
        let clock = TestClock(date("2026-12-20 09:00"))
        let first = try BuiltInTimeProvider(store: store, clock: clock)
        try await first.start(projectID: nil, at: clock.now())

        // The app quits, the Mac sleeps for two hours, and imux opens again.
        clock.advance(by: 7200)
        let second = try BuiltInTimeProvider(store: store, clock: clock)
        let running = try #require(await second.runningEntry())
        #expect(running.duration(now: clock.now()) == 7200)
    }

    @Test func failedSaveChangesNothing() async throws {
        let store = InMemoryTimeLogStore()
        let provider = try BuiltInTimeProvider(store: store)
        store.failSaves = SaveFailed()

        await #expect(throws: SaveFailed.self) {
            try await provider.start(projectID: nil, at: Date())
        }
        #expect(await provider.runningEntry() == nil)
        #expect(try store.load().entries.isEmpty)
    }

    @Test func startAndStopAreSaved() async throws {
        let url = temporaryFileURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = FileTimeLogStore(url: url)
        let provider = try BuiltInTimeProvider(store: store)
        let start = date("2026-12-20 10:00")

        try await provider.start(projectID: nil, at: start)
        #expect(try store.load().running?.start == start)

        try await provider.stop(at: start.addingTimeInterval(1800))
        let saved = try store.load()
        #expect(saved.running == nil)
        #expect(saved.entries.first?.end == start.addingTimeInterval(1800))
    }
}
