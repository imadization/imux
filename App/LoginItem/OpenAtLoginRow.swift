import ImuxCore
import SwiftUI

/// The footer row that turns Open at login on or off.
///
/// The switch shows what macOS says, never a saved setting of imux's own: off until the
/// user turns it on, and off again if they turn imux off in System Settings. A note under
/// the row says when macOS needs the user there, or when a flip didn't take.
struct OpenAtLoginRow: View {
    let launchAtLogin: LaunchAtLogin
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                Text("Open at login")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    // The switch carries the same label for VoiceOver.
                    .accessibilityHidden(true)
                Spacer(minLength: 8)
                Toggle("Open at login", isOn: isOn)
                    .toggleStyle(.switch)
                    .controlSize(.small)
                    .labelsHidden()
                    // A neutral switch: the accent is kept for Start and Stop.
                    .tint(Neutral.switchOn)
                    .disabled(launchAtLogin.pending != nil)
                    .help("Open imux when you log in to this Mac")
            }
            if let note = launchAtLogin.state.note {
                VStack(alignment: .leading, spacing: 2) {
                    Text(note)
                        .font(.caption)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    if launchAtLogin.state.showsOpenLoginItems {
                        Button("Open Login Items") {
                            launchAtLogin.openLoginItems()
                        }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .help("Open System Settings, Login Items & Extensions")
                    }
                }
                .transition(.opacity)
            }
        }
        .animation(Motion.quick.reducingMotion(reduceMotion), value: launchAtLogin.state)
    }

    private var isOn: Binding<Bool> {
        Binding {
            launchAtLogin.shownIsOn
        } set: { newValue in
            Task { await launchAtLogin.set(newValue) }
        }
    }
}
