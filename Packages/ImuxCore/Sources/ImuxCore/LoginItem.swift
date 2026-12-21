/// Whether macOS opens imux at login, as macOS reports it.
///
/// macOS owns this setting: the user can change it in System Settings at any time, so
/// imux never stores it, only reads it. macOS's "not found" is off: it's what a copy of
/// imux reads before it has ever turned this on, and what any other copy reads.
public enum LoginItemStatus: Equatable, Sendable {
    case on
    case off
    /// Turned on in imux, but macOS needs the user's say in System Settings. macOS also
    /// reports this after the user switches imux off there, so it never shows as on.
    case needsApproval
}

/// What the user asked for by flipping the switch.
public enum LoginItemChange: Equatable, Sendable {
    case turnOn
    case turnOff
}

/// What the "Open at login" row shows: the switch, a note under it, and whether the note
/// offers a button to open System Settings.
public struct LoginItemState: Equatable, Sendable {
    public let isOn: Bool
    public let note: String?
    public let showsOpenLoginItems: Bool

    public static let needsApprovalNote = "Off in System Settings, Login Items & Extensions."
    public static let failedNote =
        "macOS didn't make the change. Try in System Settings, Login Items & Extensions."

    /// The row at rest. The switch is on only when macOS says it's on.
    public init(status: LoginItemStatus) {
        switch status {
        case .on: self.init(isOn: true, note: nil, showsOpenLoginItems: false)
        case .off: self.init(isOn: false, note: nil, showsOpenLoginItems: false)
        case .needsApproval: self.init(isOn: false, note: Self.needsApprovalNote, showsOpenLoginItems: true)
        }
    }

    /// The row after asking macOS for `change`, given the status read straight after.
    ///
    /// Whether the call threw doesn't matter: the status read straight after is what's
    /// true, so it decides. Getting what was asked for is success; "needs approval" keeps
    /// its own note, which says more than "it didn't work".
    public static func after(_ change: LoginItemChange, status: LoginItemStatus) -> LoginItemState {
        switch (change, status) {
        case (.turnOn, .on), (.turnOff, .off), (_, .needsApproval):
            LoginItemState(status: status)
        case (.turnOn, .off), (.turnOff, .on):
            LoginItemState(isOn: status == .on, note: failedNote, showsOpenLoginItems: true)
        }
    }

    private init(isOn: Bool, note: String?, showsOpenLoginItems: Bool) {
        self.isOn = isOn
        self.note = note
        self.showsOpenLoginItems = showsOpenLoginItems
    }
}
