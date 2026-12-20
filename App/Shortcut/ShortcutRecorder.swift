import AppKit
import ImuxCore
import KeyboardShortcuts
import SwiftUI

/// The footer row that shows and changes the start and stop shortcut.
///
/// Click the key caps, then type a new combo: Esc cancels, Delete turns the shortcut off.
/// This is imux's own control, so it follows the design system; KeyboardShortcuts only
/// saves and registers what it records. While recording, the shortcut is off and every key
/// press in imux comes here, so ⌘Q or Return can't quit imux or press Start.
struct ShortcutRecorder: View {
    @Binding var isRecording: Bool
    @State private var shortcut = KeyboardShortcuts.getShortcut(for: .toggleTimer)
    @State private var isTakenBySystem = false
    /// Why the last combo typed wasn't taken. Seeded only by previews.
    @State private var problem: ShortcutProblem?
    @State private var monitor: Any?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    init(isRecording: Binding<Bool>, problem: ShortcutProblem? = nil) {
        _isRecording = isRecording
        _problem = State(initialValue: problem)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                // Always two lines, so the footer keeps its height whatever the caps show.
                Text("Start or stop\nfrom anywhere")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityLabel("Start or stop from anywhere")
                Spacer(minLength: 8)
                button
            }
            if let note {
                Text(note)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .transition(.opacity)
            }
        }
        .animation(Motion.quick.reducingMotion(reduceMotion), value: note)
        .onAppear(perform: readShortcut)
        .onDisappear(perform: stopRecording)
    }

    private var button: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.recorder, style: .continuous)
        return Button(action: startRecording) {
            HStack(spacing: 4) {
                if isRecording {
                    KeyCap(text: "Type your shortcut…", isPrompt: true)
                } else {
                    ForEach(Array(caps.enumerated()), id: \.offset) { _, cap in
                        KeyCap(text: cap)
                    }
                }
            }
            .padding(.horizontal, 5)
            .frame(height: 32)
            .background(Neutral.fill2, in: shape)
            .overlay {
                shape
                    .strokeBorder(Color.accentColor, lineWidth: 2)
                    .opacity(isRecording ? 1 : 0)
            }
            .animation(Motion.quick.reducingMotion(reduceMotion), value: isRecording)
        }
        .buttonStyle(RecorderButtonStyle())
        // The key caps keep their size; the label beside them wraps instead.
        .fixedSize()
        .help("Press, then type a new shortcut")
        .accessibilityLabel(accessibilityLabel)
    }

    private var caps: [String] {
        shortcut?.keyCaps ?? ["Off"]
    }

    private var note: String? {
        if isRecording { return problem?.message }
        return isTakenBySystem ? KeyCombo.takenBySystemMessage : nil
    }

    private var accessibilityLabel: String {
        if isRecording { return "Recording a new shortcut" }
        guard let shortcut else { return "Start or stop shortcut, off. Press to set one." }
        return "Start or stop shortcut, \(shortcut.spokenName). Press to change it."
    }

    private func startRecording() {
        guard monitor == nil else { return }
        problem = nil
        KeyboardShortcuts.disable(.toggleTimer)
        isRecording = true
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            MainActor.assumeIsolated { record(event) }
            return nil
        }
    }

    private func record(_ event: NSEvent) {
        let modifiers = event.modifierFlags.intersection([.control, .option, .shift, .command])
        let keyCode = Int(event.keyCode)
        if modifiers.isEmpty && keyCode == 53 {  // Esc
            stopRecording()
            return
        }
        if modifiers.isEmpty && (keyCode == 51 || keyCode == 117) {  // Delete, forward delete
            KeyboardShortcuts.setShortcut(nil, for: .toggleTimer)
            stopRecording()
            return
        }
        guard let typed = KeyboardShortcuts.Shortcut(event: event) else { return }
        if let problem = KeyCombo(typed).problem {
            self.problem = problem
            return
        }
        KeyboardShortcuts.setShortcut(typed, for: .toggleTimer)
        stopRecording()
    }

    /// The one way out of recording, whether by a key, Esc, Delete or the panel closing.
    private func stopRecording() {
        if let monitor {
            NSEvent.removeMonitor(monitor)
        }
        monitor = nil
        problem = nil
        KeyboardShortcuts.enable(.toggleTimer)
        isRecording = false
        readShortcut()
    }

    private func readShortcut() {
        shortcut = KeyboardShortcuts.getShortcut(for: .toggleTimer)
        isTakenBySystem = shortcut?.isTakenBySystem ?? false
    }
}

/// One key of the shortcut, drawn like a key cap: no shadow, a hairline edge. A prompt
/// ("Type your shortcut…") sits in the same cap, quieter, since it isn't a key.
private struct KeyCap: View {
    let text: String
    var isPrompt = false

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Radius.keyCap, style: .continuous)
        Text(text)
            .font(.system(size: 12, weight: isPrompt ? .regular : .semibold))
            .foregroundStyle(isPrompt ? .secondary : .primary)
            .padding(.horizontal, text.count > 1 ? 5 : 0)
            .frame(minWidth: 22, minHeight: 22)
            .background(Color(nsColor: .windowBackgroundColor), in: shape)
            .overlay(shape.strokeBorder(Neutral.line, lineWidth: 0.5))
    }
}

/// A 1 pt rise on hover and a small press, per the design rules.
private struct RecorderButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Pressable(configuration: configuration)
    }

    private struct Pressable: View {
        let configuration: Configuration
        @State private var isHovered = false
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            configuration.label
                .offset(y: isHovered && !reduceMotion ? -1 : 0)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.96 : 1)
                .onHover { isHovered = $0 }
                .animation(Motion.quick.reducingMotion(reduceMotion), value: isHovered)
                .animation(Motion.quick.reducingMotion(reduceMotion), value: configuration.isPressed)
        }
    }
}

#if DEBUG
#Preview("Shortcut") {
    ShortcutRecorder(isRecording: .constant(false))
        .padding(16)
        .frame(width: 280)
}

#Preview("Recording, not allowed") {
    ShortcutRecorder(isRecording: .constant(true), problem: .takesOtherAppsKeys)
        .padding(16)
        .frame(width: 280)
}
#endif
