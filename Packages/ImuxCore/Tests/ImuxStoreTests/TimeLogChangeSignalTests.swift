import Foundation
import Testing
@testable import ImuxStore

/// Waits up to two seconds for `condition`.
func eventually(_ condition: () -> Bool) async throws -> Bool {
    for _ in 0..<200 {
        if condition() { return true }
        try await Task.sleep(for: .milliseconds(10))
    }
    return condition()
}

@Suite("Change signal")
struct TimeLogChangeSignalTests {
    @Test func theNameBelongsToTheGroup() {
        let signal = TimeLogChangeSignal(groupIdentifier: "ABCDE12345.app.imux")
        #expect(signal.name == "ABCDE12345.app.imux.time-log-changed")
    }

    @Test func anObserverHearsAPost() async throws {
        let signal = TimeLogChangeSignal(groupIdentifier: "test.\(UUID().uuidString)")
        let heard = Counter()
        let observation = signal.observe(heard.increment)

        signal.post()

        #expect(try await eventually { heard.value >= 1 })
        observation.cancel()
    }

    @Test func aCancelledObserverHearsNothing() async throws {
        let signal = TimeLogChangeSignal(groupIdentifier: "test.\(UUID().uuidString)")
        let heard = Counter()
        let observation = signal.observe(heard.increment)
        // It was listening, so silence after cancelling means the cancel worked.
        signal.post()
        #expect(try await eventually { heard.value >= 1 })
        observation.cancel()
        let before = heard.value

        signal.post()
        try await Task.sleep(for: .milliseconds(200))

        #expect(heard.value == before)
    }

    @Test func aSavedChangePostsTheSignal() async throws {
        let folder = TemporaryFolder()
        let signal = TimeLogChangeSignal(groupIdentifier: "test.\(UUID().uuidString)")
        let heard = Counter()
        let observation = signal.observe(heard.increment)
        let store = try readyStore(in: folder, onSaved: signal.post)

        try store.update { try $0.start(at: date("2026-12-20 09:00")) }

        #expect(try await eventually { heard.value >= 1 })
        observation.cancel()
    }
}
