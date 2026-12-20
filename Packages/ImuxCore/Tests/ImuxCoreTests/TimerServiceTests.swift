import Foundation
import Testing
@testable import ImuxCore

@Suite("Timer service")
@MainActor
struct TimerServiceTests {
    @Test func toggleStartsThenStops() async throws {
        let clock = TestClock(date("2026-12-20 09:00"))
        let provider = try BuiltInTimeProvider(store: InMemoryTimeLogStore(), clock: clock)
        let service = TimerService(provider: provider, clock: clock, calendar: calendar("UTC"))
        await service.refresh()
        #expect(!service.isRunning)
        #expect(service.currentProject?.name == "General")

        await service.toggle()
        #expect(service.isRunning)

        clock.advance(by: 1500)
        #expect(service.todayTotal(now: clock.now()) == 1500)

        await service.toggle()
        #expect(!service.isRunning)
        clock.advance(by: 600)
        #expect(service.todayTotal(now: clock.now()) == 1500)
    }

    @Test func todayTotalAddsEarlierEntries() async throws {
        let clock = TestClock(date("2026-12-20 09:00"))
        let provider = try BuiltInTimeProvider(store: InMemoryTimeLogStore(), clock: clock)
        let service = TimerService(provider: provider, clock: clock, calendar: calendar("UTC"))
        await service.start()
        clock.advance(by: 3600)
        await service.stop()
        clock.advance(by: 600)
        await service.start()
        clock.advance(by: 120)
        #expect(service.todayTotal(now: clock.now()) == 3720)
    }

    @Test func switchWhileRunningKeepsTodaysTotalAndSplitsItByProject() async throws {
        let clock = TestClock(date("2026-12-20 09:00"))
        let provider = try BuiltInTimeProvider(store: InMemoryTimeLogStore(), clock: clock)
        let service = TimerService(provider: provider, clock: clock, calendar: calendar("UTC"))
        await service.refresh()
        let general = try #require(service.currentProjectID)
        #expect(await service.addProject(named: "Orbit"))
        let orbit = try #require(service.projects.first { $0.name == "Orbit" })
        await service.switchProject(to: general)

        await service.start()
        clock.advance(by: 3600)
        await service.switchProject(to: orbit.id)
        clock.advance(by: 1800)

        #expect(service.running?.projectID == orbit.id)
        #expect(service.currentProject == orbit)
        #expect(service.todayTotal(now: clock.now()) == 5400)
        #expect(service.todayTotal(for: general, now: clock.now()) == 3600)
        #expect(service.todayTotal(for: orbit.id, now: clock.now()) == 1800)
    }

    @Test func addProjectMakesItTheCurrentProject() async throws {
        let provider = try BuiltInTimeProvider(store: InMemoryTimeLogStore())
        let service = TimerService(provider: provider)
        await service.refresh()
        #expect(await service.addProject(named: "Orbit"))
        #expect(service.projects.map(\.name) == ["General", "Orbit"])
        #expect(service.currentProject?.name == "Orbit")
        #expect(!service.isRunning)
    }

    @Test func addProjectWhileRunningMovesTheTimerToIt() async throws {
        let clock = TestClock(date("2026-12-20 09:00"))
        let provider = try BuiltInTimeProvider(store: InMemoryTimeLogStore(), clock: clock)
        let service = TimerService(provider: provider, clock: clock, calendar: calendar("UTC"))
        await service.start()
        let general = try #require(service.currentProjectID)
        clock.advance(by: 600)

        #expect(await service.addProject(named: "Orbit"))
        clock.advance(by: 300)

        #expect(service.currentProject?.name == "Orbit")
        #expect(service.running?.projectID == service.currentProjectID)
        #expect(service.todayTotal(for: general, now: clock.now()) == 600)
        #expect(service.todayTotal(now: clock.now()) == 900)
    }

    @Test func addProjectWithABlankNameShowsAMessage() async throws {
        let provider = try BuiltInTimeProvider(store: InMemoryTimeLogStore())
        let service = TimerService(provider: provider)
        await service.refresh()
        #expect(!(await service.addProject(named: "  ")))
        #expect(service.projects.count == 1)
        #expect(service.lastError == "Give the project a name.")
    }

    @Test func failedActionShowsAMessage() async throws {
        let store = InMemoryTimeLogStore()
        let provider = try BuiltInTimeProvider(store: store)
        let service = TimerService(provider: provider)
        store.failSaves = SaveFailed()
        await service.start()
        #expect(!service.isRunning)
        #expect(service.lastError == "imux couldn't save that change. Your time log is unchanged.")
    }
}
