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
