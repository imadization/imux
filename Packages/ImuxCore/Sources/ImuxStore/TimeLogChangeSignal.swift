import Foundation
import notify
import Synchronization

/// Tells every process that shares the store, the app and the widget, that the time log changed.
///
/// It's a Darwin notification named after the App Group. It carries no data: whoever hears it
/// reads the store again, and an unchanged generation makes that read cheap. Nothing polls, so
/// an idle imux stays asleep until something really changes.
public struct TimeLogChangeSignal: Sendable {
    public let name: String

    public init(groupIdentifier: String) {
        name = "\(groupIdentifier).time-log-changed"
    }

    public func post() {
        _ = notify_post(name)
    }

    /// Calls `handler` on a background queue each time the signal is posted, until the
    /// observation is cancelled or released. A post from this process is heard too.
    public func observe(_ handler: @escaping @Sendable () -> Void) -> Observation {
        var token: Int32 = 0
        let status = notify_register_dispatch(name, &token, DispatchQueue.global(qos: .utility)) { @Sendable _ in
            handler()
        }
        return Observation(token: status == NOTIFY_STATUS_OK ? token : nil)
    }

    /// Keeps a registration alive. Releasing it stops the handler.
    public final class Observation: Sendable {
        private let token: Mutex<Int32?>

        init(token: Int32?) {
            self.token = Mutex(token)
        }

        deinit {
            cancel()
        }

        public func cancel() {
            token.withLock { token in
                if let registered = token {
                    notify_cancel(registered)
                    token = nil
                }
            }
        }
    }
}
