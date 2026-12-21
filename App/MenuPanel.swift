import AppKit
import ImuxCore
import KeyboardShortcuts
import SwiftUI

/// The panel that opens from the menu bar: project switcher, live time, today's total, and Start or Stop.
///
/// Design rules: system glass for the button, plain fills elsewhere, no shadows anywhere,
/// tabular figures for every number, and motion that steps aside for Reduce Motion.
struct MenuPanel: View {
    let model: AppModel
    @State private var showsProjects: Bool
    @State private var isAddingProject = false
    @State private var isRecordingShortcut = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// `showsProjects` starts the project list unfolded, for previews.
    init(model: AppModel, showsProjects: Bool = false) {
        self.model = model
        _showsProjects = State(initialValue: showsProjects)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let timer = model.timer {
                ProjectSwitcher(model: model, timer: timer, isOpen: $showsProjects, isAddingProject: $isAddingProject)
                elapsed(timer)
                today(timer)
                startStopButton(timer)
                if let message = timer.lastError {
                    errorText(message)
                }
            } else if let message = model.startupError {
                errorText(message)
            }
            Divider()
            footer
        }
        .padding(Space.panelPadding)
        .frame(width: 280)
        .animation(Motion.quick.reducingMotion(reduceMotion), value: model.isRunning)
        .task {
            // Open at login can change in System Settings while the panel is closed.
            await model.launchAtLogin.refresh()
            await model.refresh()
            // Until the first start of a week, each open unfolds the projects.
            // Start still works in one click; nothing changes the timer.
            if model.timer?.suggestsProjectPick == true {
                withAnimation(Motion.settle.reducingMotion(reduceMotion)) {
                    showsProjects = true
                }
            }
        }
    }

    @ViewBuilder
    private func elapsed(_ timer: TimerService) -> some View {
        Group {
            if let running = timer.running {
                // Self-updating text: SwiftUI redraws only these digits each second.
                Text(timerInterval: running.start...Date.distantFuture, countsDown: false)
            } else {
                Text("0:00")
                    .foregroundStyle(.tertiary)
            }
        }
        .font(.system(size: 40, weight: .semibold, design: .rounded))
        .monospacedDigit()
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityLabel(timer.isRunning ? "Elapsed \(DurationText.spoken(model.elapsed))" : "Timer stopped")
    }

    private func today(_ timer: TimerService) -> some View {
        let now = Date()
        let total = timer.todayTotal(now: now)
        return HStack {
            Text("Today")
                .foregroundStyle(.secondary)
            Spacer()
            Group {
                if timer.isRunning {
                    // Counts up from the moment that makes it equal today's total.
                    Text(timerInterval: now.addingTimeInterval(-total)...Date.distantFuture, countsDown: false)
                } else {
                    Text(DurationText.clock(total))
                }
            }
            .monospacedDigit()
        }
        .font(.subheadline)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("Today, \(DurationText.spoken(total))")
    }

    private func startStopButton(_ timer: TimerService) -> some View {
        Button {
            Task { await model.toggle() }
        } label: {
            Label(timer.isRunning ? "Stop" : "Start", systemImage: timer.isRunning ? "stop.fill" : "play.fill")
                .contentTransition(.symbolEffect(.replace))
                .frame(maxWidth: .infinity)
        }
        .buttonStyle(.glassProminent)
        .buttonBorderShape(.capsule)
        .controlSize(.large)
        // Return belongs to the project name field, or the shortcut recorder, while they're in use.
        .keyboardShortcut(isAddingProject || isRecordingShortcut ? nil : .defaultAction)
        .disabled(timer.isBusy)
        .help(startStopHelp)
        .accessibilityLabel(timer.isRunning ? "Stop timer" : "Start timer")
    }

    private var startStopHelp: String {
        guard let shortcut = KeyboardShortcuts.getShortcut(for: .toggleTimer) else {
            return "Start or stop the timer"
        }
        return "Start or stop the timer  \(shortcut.keyCaps.joined())"
    }

    private func errorText(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.triangle")
            .font(.callout)
            .foregroundStyle(.red)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var footer: some View {
        VStack(alignment: .leading, spacing: 10) {
            ShortcutRecorder(isRecording: $isRecordingShortcut)
            OpenAtLoginRow(launchAtLogin: model.launchAtLogin)
            HStack {
                Spacer()
                Button("Quit imux") {
                    NSApplication.shared.terminate(nil)
                }
                .buttonStyle(.borderless)
                .keyboardShortcut("q")
            }
        }
        .font(.callout)
    }
}

#if DEBUG
#Preview("Stopped") {
    MenuPanel(model: .preview(running: false))
}

#Preview("Running") {
    MenuPanel(model: .preview(running: true))
}

#Preview("Projects unfolded") {
    MenuPanel(model: .preview(running: true), showsProjects: true)
}

#Preview("New week") {
    MenuPanel(model: .preview(running: false, newWeek: true))
}

#Preview("Open at login, off in System Settings") {
    MenuPanel(model: .preview(running: false, loginItem: .needsApproval))
}
#endif
