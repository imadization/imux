import Foundation
import ImuxCore
import Observation
import ServiceManagement

/// Something that can turn Open at login on or off. The real one asks macOS; previews use
/// a fixed one, so rendering a preview never changes the Mac's login items.
///
/// Not tied to the main actor: register and unregister wait on a system process, so they
/// run off the main thread.
protocol LoginItemService: Sendable {
    var status: LoginItemStatus { get }
    func register() throws
    func unregister() throws
    func openSettings()
}

/// imux itself as a login item, through ServiceManagement. The only code that talks to it.
struct SystemLoginItem: LoginItemService {
    var status: LoginItemStatus {
        switch SMAppService.mainApp.status {
        case .enabled: .on
        case .requiresApproval: .needsApproval
        // Not found is what a copy reads before it has ever turned this on, and what any
        // other copy of imux reads, so it means off rather than an error.
        case .notRegistered, .notFound: .off
        @unknown default: .off
        }
    }

    func register() throws {
        try SMAppService.mainApp.register()
    }

    func unregister() throws {
        try SMAppService.mainApp.unregister()
    }

    func openSettings() {
        SMAppService.openSystemSettingsLoginItems()
    }
}

/// Whether imux opens at login, as the panel shows it.
///
/// macOS owns the setting, so imux keeps no copy of its own: it reads the status when the
/// panel opens and after every flip. While macOS answers a flip, `pending` holds what the
/// user asked for, and further flips wait.
@MainActor
@Observable
final class LaunchAtLogin {
    private(set) var state: LoginItemState
    /// What the user flipped the switch to, while macOS is still answering.
    private(set) var pending: Bool?

    @ObservationIgnored private let service: any LoginItemService

    /// What the switch shows: the user's flip while it's in progress, then macOS's answer.
    var shownIsOn: Bool { pending ?? state.isOn }

    /// Reads the status once, at launch, so the first panel open has nothing to catch up on.
    init(service: any LoginItemService) {
        self.service = service
        state = LoginItemState(status: service.status)
    }

    /// Reads the status again, in case it changed in System Settings since the last look.
    func refresh() async {
        guard pending == nil else { return }
        let service = self.service
        let status = await Task.detached { service.status }.value
        // A flip that started meanwhile sets the state itself when it's done.
        guard pending == nil else { return }
        state = LoginItemState(status: status)
    }

    func set(_ isOn: Bool) async {
        guard pending == nil, isOn != state.isOn else { return }
        pending = isOn
        let service = self.service
        let status = await Task.detached {
            // A throw alone doesn't say what happened; the status read after it does.
            if isOn { try? service.register() } else { try? service.unregister() }
            return service.status
        }.value
        state = .after(isOn ? .turnOn : .turnOff, status: status)
        pending = nil
    }

    func openLoginItems() {
        service.openSettings()
    }
}

#if DEBUG
/// A login item for previews: it starts at `status` and flips when asked, without touching
/// the Mac's real login items.
final class FixedLoginItem: LoginItemService, @unchecked Sendable {
    private let lock = NSLock()
    private var current: LoginItemStatus

    init(_ status: LoginItemStatus) { current = status }

    var status: LoginItemStatus { lock.withLock { current } }

    func register() throws { lock.withLock { current = .on } }

    func unregister() throws { lock.withLock { current = .off } }

    func openSettings() {}
}
#endif
