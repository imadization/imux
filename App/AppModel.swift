import Foundation
import ImuxCore
import Observation

/// Owns the timer and the once-a-minute tick that keeps the menu bar text current.
///
/// The menu bar shows hours and minutes, so it only needs to change when the
/// running time crosses a minute. Nothing else redraws while imux is idle.
@MainActor
@Observable
final class AppModel {
    let timer: TimerService?
    let startupError: String?
    /// The time the menu bar text was last worked out from.
    private(set) var now = Date()

    @ObservationIgnored private var tickTask: Task<Void, Never>?

    init() {
        do {
            let url = try FileTimeLogStore.defaultURL()
            let store = FileTimeLogStore(url: url)
            let provider = try BuiltInTimeProvider(store: store)
            timer = TimerService(provider: provider)
            startupError = nil
        } catch {
            timer = nil
            startupError = TimerService.message(for: error)
        }
        Task { await self.refresh() }
    }

    var isRunning: Bool { timer?.isRunning ?? false }

    /// Seconds on the running timer, as of the last tick.
    var elapsed: TimeInterval {
        guard let running = timer?.running else { return 0 }
        return running.duration(now: now)
    }

    func refresh() async {
        await timer?.refresh()
        now = Date()
        restartTick()
    }

    func toggle() async {
        await timer?.toggle()
        now = Date()
        restartTick()
    }

    private func restartTick() {
        tickTask?.cancel()
        guard let start = timer?.running?.start else { return }
        tickTask = Task { [weak self] in
            while !Task.isCancelled {
                let next = DurationText.nextMinuteBoundary(after: Date(), start: start)
                // Task.sleep uses the continuous clock, so after the Mac wakes
                // a late tick fires straight away and the text catches up.
                try? await Task.sleep(for: .seconds(max(0.05, next.timeIntervalSinceNow)))
                guard !Task.isCancelled else { return }
                self?.now = Date()
            }
        }
    }
}
