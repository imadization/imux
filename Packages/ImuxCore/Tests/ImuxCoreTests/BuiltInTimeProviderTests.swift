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

    @Test func theLastProjectIsResumedAfterARestart() async throws {
        let url = temporaryFileURL()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let store = FileTimeLogStore(url: url)
        let first = try BuiltInTimeProvider(store: store)
        let orbit = try await first.addProject(named: "Orbit")
        try await first.switchProject(to: orbit.id, at: date("2026-12-20 10:00"))

        // imux quits and opens again; Start with no project picks up where it left off.
        let second = try BuiltInTimeProvider(store: FileTimeLogStore(url: url))
        #expect(await second.currentProjectID() == orbit.id)
        let entry = try await second.start(projectID: nil, at: date("2026-12-20 10:05"))
        #expect(entry.projectID == orbit.id)
    }

    @Test func failedSwitchChangesNothing() async throws {
        let store = InMemoryTimeLogStore()
        let provider = try BuiltInTimeProvider(store: store)
        let orbit = try await provider.addProject(named: "Orbit")
        let running = try await provider.start(projectID: nil, at: date("2026-12-20 09:00"))
        store.failSaves = SaveFailed()

        await #expect(throws: SaveFailed.self) {
            try await provider.switchProject(to: orbit.id, at: date("2026-12-20 10:00"))
        }
        #expect(await provider.runningEntry() == running)
        #expect(await provider.currentProjectID() == running.projectID)
        #expect(try store.load().entries == [running])
    }

    @Test func failedAddChangesNothing() async throws {
        let store = InMemoryTimeLogStore()
        let provider = try BuiltInTimeProvider(store: store)
        store.failSaves = SaveFailed()

        await #expect(throws: SaveFailed.self) {
            try await provider.addProject(named: "Orbit")
        }
        #expect(await provider.projects().map(\.name) == ["General"])
    }
}
