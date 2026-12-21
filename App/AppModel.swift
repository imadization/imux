import Foundation
import ImuxCore
import ImuxStore
import KeyboardShortcuts
import Observation

/// Owns the timer, the once-a-minute tick that keeps the menu bar text current, and
/// whether imux opens at login.
///
/// The menu bar shows hours and minutes, so it only needs to change when the
/// running time crosses a minute. Nothing else redraws while imux is idle. A change the
/// widget saves arrives as a signal, and the timer reads the store again.
@MainActor
@Observable
final class AppModel {
    let timer: TimerService?
    let startupError: String?
    let launchAtLogin: LaunchAtLogin
    /// The time the menu bar text was last worked out from.
    private(set) var now = Date()

    @ObservationIgnored private var tickTask: Task<Void, Never>?
    /// Hears changes saved elsewhere, such as the widget's Start and Stop.
    @ObservationIgnored private var storeChanges: TimeLogChangeSignal.Observation?

    init() {
        launchAtLogin = LaunchAtLogin(service: SystemLoginItem())
        // Xcode previews may start the app itself. They get an empty log in memory and never
        // open the real store, move the log, hear the signal or register the shortcut.
        guard !RunContext.isPreview(ProcessInfo.processInfo.environment) else {
            // An in-memory store can't fail to load.
            timer = TimerService(provider: try! BuiltInTimeProvider(store: InMemoryTimeLogStore()))
            startupError = nil
            Task { await self.refresh() }
            return
        }
        let signal = (try? StoreLocation.groupIdentifier()).map(TimeLogChangeSignal.init(groupIdentifier:))
        do {
            let store = try Self.openStore(signal: signal)
            timer = TimerService(provider: try BuiltInTimeProvider(store: store))
            startupError = nil
        } catch {
            timer = nil
            startupError = StoreMessages.launchMessage(for: error)
        }
        storeChanges = signal?.observe { [weak self] in
            Task { @MainActor in await self?.refresh() }
        }
        Task { await self.refresh() }
        // The global shortcut does what Start/Stop does. On key up, so holding the keys
        // never toggles twice. Only the real app listens; previews never register it.
        // KeyboardShortcuts plans to deprecate onKeyUp; events(_:for:) is its replacement.
        Task { [weak self] in
            for await _ in KeyboardShortcuts.events(.keyUp, for: .toggleTimer) {
                await self?.toggle()
            }
        }
    }

    /// Opens the shared store in the App Group container. On the first launch after the move
    /// to it, this moves the old `time-log.json` in first; see `LogMove`. Every saved change
    /// posts `signal`, so the widget and this app hear each other.
    private static func openStore(signal: TimeLogChangeSignal?) throws -> SharedTimeLogStore {
        let group = try StoreLocation.groupIdentifier()
        let move = LogMove(
            legacyFolder: try StoreLocation.legacyFolder(),
            storeFolder: try StoreLocation.sharedFolder(groupIdentifier: group),
            anotherCopyIsRunning: { SingleCopy.anotherCopyIsRunning() },
            onSaved: { signal?.post() }
        )
        return try move.run().store
    }

    /// A model around a timer that is already set up, for previews.
    init(timer: TimerService, launchAtLogin: LaunchAtLogin) {
        self.timer = timer
        startupError = nil
        self.launchAtLogin = launchAtLogin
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
        catchUp()
    }

    func toggle() async {
        await timer?.toggle()
        catchUp()
    }

    /// A switch while running starts a new entry, so the menu bar counts from there.
    func switchProject(to projectID: Project.ID) async {
        await timer?.switchProject(to: projectID)
        catchUp()
    }

    /// Adds a project and switches to it. False if it couldn't; the timer has the message.
    func addProject(named name: String) async -> Bool {
        guard let timer else { return false }
        let added = await timer.addProject(named: name)
        catchUp()
        return added
    }

    private func catchUp() {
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

#if DEBUG
extension AppModel {
    /// Three sample projects with some of today's time. Nothing is saved to disk.
    /// `newWeek` moves the sample time back a week, so nothing is tracked this week yet.
    /// `loginItem` is what the Open at login switch starts at; the Mac's real login items
    /// are never touched.
    static func preview(running: Bool, newWeek: Bool = false, loginItem: LoginItemStatus = .off) -> AppModel {
        let orbit = Project(name: "Orbit dashboard")
        let site = Project(name: "Marketing site")
        let tools = Project(name: "Internal tools")
        let now = Date()
        let shift: TimeInterval = newWeek ? -7 * 86_400 : 0
        var entries = [
            TimeEntry(projectID: site.id, start: now.addingTimeInterval(shift - 4 * 3600), end: now.addingTimeInterval(shift - 2.9 * 3600)),
            TimeEntry(projectID: tools.id, start: now.addingTimeInterval(shift - 2.8 * 3600), end: now.addingTimeInterval(shift - 2.1 * 3600)),
        ]
        if running {
            entries.append(TimeEntry(projectID: orbit.id, start: now.addingTimeInterval(-6452)))
        }
        let log = TimeLog(projects: [orbit, site, tools], entries: entries, currentProjectID: orbit.id)
        // An in-memory store can't fail to load.
        let provider = try! BuiltInTimeProvider(store: InMemoryTimeLogStore(log))
        return AppModel(
            timer: TimerService(provider: provider),
            launchAtLogin: LaunchAtLogin(service: FixedLoginItem(loginItem))
        )
    }
}
#endif
