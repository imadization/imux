import Foundation
import Observation

/// Something that can turn Open at login on or off. The app's real one asks macOS; previews
/// and tests use stand-ins, so they never change the Mac's login items.
///
/// Not tied to the main actor: register and unregister wait on a system process, so they
/// run off the main thread.
public protocol LoginItemService: Sendable {
    var status: LoginItemStatus { get }
    func register() throws
    func unregister() throws
    func openSettings()
}

/// Whether imux opens at login, as the panel shows it.
///
/// macOS owns the setting, so imux keeps no copy of its own: it reads the status when the
/// panel opens and after every flip. While macOS answers a flip, `pending` holds what the
/// user asked for, and further flips wait.
@MainActor
@Observable
public final class LaunchAtLogin {
    public private(set) var state: LoginItemState
    /// What the user flipped the switch to, while macOS is still answering.
    public private(set) var pending: Bool?

    @ObservationIgnored private let service: any LoginItemService
    /// Counts flips, so a read that began before one never writes over its answer.
    @ObservationIgnored private var flips = 0

    /// What the switch shows: the user's flip while it's in progress, then macOS's answer.
    public var shownIsOn: Bool { pending ?? state.isOn }

    /// Reads the status once, at launch, so the first panel open has nothing to catch up on.
    public init(service: any LoginItemService) {
        self.service = service
        state = LoginItemState(status: service.status)
    }

    /// Reads the status again, in case it changed in System Settings since the last look.
    public func refresh() async {
        guard pending == nil else { return }
        let flipsBefore = flips
        let service = self.service
        let status = await Task.detached { service.status }.value
        // A flip that started meanwhile, finished or not, has a newer answer than this read.
        guard flips == flipsBefore else { return }
        state = LoginItemState(status: status)
    }

    public func set(_ isOn: Bool) async {
        guard pending == nil, isOn != state.isOn else { return }
        pending = isOn
        flips += 1
        let service = self.service
        let status = await Task.detached {
            // A throw alone doesn't say what happened; the status read after it does.
            if isOn { try? service.register() } else { try? service.unregister() }
            return service.status
        }.value
        state = .after(isOn ? .turnOn : .turnOff, status: status)
        pending = nil
    }

    public func openLoginItems() {
        service.openSettings()
    }
}
