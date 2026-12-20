import Foundation
import ImuxCore
import ServiceManagement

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
