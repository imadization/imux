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
        let running = try #require(try await second.runningEntry())
        #expect(running.duration(now: clock.now()) == 7200)
    }

    @Test func aChangeMadeElsewhereIsSeen() async throws {
        // Two providers on one store stand in for the app and the widget.
        let store = InMemoryTimeLogStore()
        let app = try BuiltInTimeProvider(store: store)
        let widget = try BuiltInTimeProvider(store: store)

        let started = try await app.start(projectID: nil, at: date("2026-12-20 09:00"))
        #expect(try await widget.runningEntry() == started)

        try await widget.stop(at: date("2026-12-20 10:00"))
        #expect(try await app.runningEntry() == nil)
        await #expect(throws: TimerError.alreadyRunning) {
            try await app.start(projectID: nil, at: date("2026-12-20 10:30"))
            try await widget.start(projectID: nil, at: date("2026-12-20 10:31"))
        }
        #expect(try store.load().entries.filter(\.isRunning).count == 1)
    }

    @Test func failedSaveChangesNothing() async throws {
        let store = InMemoryTimeLogStore()
        let provider = try BuiltInTimeProvider(store: store)
        store.failSaves = SaveFailed()

        await #expect(throws: SaveFailed.self) {
            try await provider.start(projectID: nil, at: Date())
        }
        #expect(try await provider.runningEntry() == nil)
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
        #expect(try await second.currentProjectID() == orbit.id)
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
        #expect(try await provider.runningEntry() == running)
        #expect(try await provider.currentProjectID() == running.projectID)
        #expect(try store.load().entries == [running])
    }

    @Test func failedAddChangesNothing() async throws {
        let store = InMemoryTimeLogStore()
        let provider = try BuiltInTimeProvider(store: store)
        store.failSaves = SaveFailed()

        await #expect(throws: SaveFailed.self) {
            try await provider.addProject(named: "Orbit")
        }
        #expect(try await provider.projects().map(\.name) == ["General"])
    }
}
