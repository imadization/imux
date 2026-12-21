import Foundation
import Testing
@testable import ImuxCore

/// How the Open at login switch keeps to macOS's real state when reads and flips overlap.
@Suite("Launch at login")
@MainActor
struct LaunchAtLoginTests {
    @Test(.timeLimit(.minutes(1)))
    func aFinishedFlipIsntUndoneByAnOlderRead() async {
        let service = HeldLoginItem(.off)
        let launchAtLogin = LaunchAtLogin(service: service)
        // The panel opens: its read starts while the status is off, and is slow to answer.
        service.holdNextStatusRead()
        async let refreshing: Void = launchAtLogin.refresh()
        await service.heldReadBegan()
        // The user turns it on, and macOS answers before that older read does.
        await launchAtLogin.set(true)
        #expect(launchAtLogin.state.isOn)
        service.releaseHeldRead()
        await refreshing
        #expect(launchAtLogin.state.isOn)
    }
}

/// A login item whose next status read can be held: it reports the status as it was when
/// the read began, and answers only when released.
final class HeldLoginItem: LoginItemService, @unchecked Sendable {
    private let lock = NSLock()
    private var current: LoginItemStatus
    private var holdsNextRead = false
    private var heldReadHasBegun = false
    private var heldReadWaiter: CheckedContinuation<Void, Never>?
    private let release = DispatchSemaphore(value: 0)

    init(_ status: LoginItemStatus) { current = status }

    func holdNextStatusRead() {
        lock.withLock { holdsNextRead = true }
    }

    var status: LoginItemStatus {
        let (held, value, waiter) = lock.withLock {
            let held = holdsNextRead
            holdsNextRead = false
            var waiter: CheckedContinuation<Void, Never>?
            if held {
                heldReadHasBegun = true
                waiter = heldReadWaiter
                heldReadWaiter = nil
            }
            return (held, current, waiter)
        }
        guard held else { return value }
        waiter?.resume()
        release.wait()
        return value
    }

    /// Returns once the held read has begun.
    func heldReadBegan() async {
        await withCheckedContinuation { continuation in
            let begun = lock.withLock {
                if heldReadHasBegun { return true }
                heldReadWaiter = continuation
                return false
            }
            if begun { continuation.resume() }
        }
    }

    func releaseHeldRead() {
        release.signal()
    }

    func register() throws { lock.withLock { current = .on } }

    func unregister() throws { lock.withLock { current = .off } }

    func openSettings() {}
}
