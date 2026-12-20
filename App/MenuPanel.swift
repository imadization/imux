import AppKit
import ImuxCore
import SwiftUI

/// The panel that opens from the menu bar: project, live time, today's total, and Start or Stop.
///
/// Design rules: system glass for the button, plain fills elsewhere, no shadows anywhere,
/// tabular figures for every number, and motion that steps aside for Reduce Motion.
struct MenuPanel: View {
    let model: AppModel
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            if let timer = model.timer {
                header(timer)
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
        .padding(16)
        .frame(width: 280)
        .animation(reduceMotion ? nil : .spring(duration: 0.38, bounce: 0.12), value: model.isRunning)
        .task { await model.refresh() }
    }

    private func header(_ timer: TimerService) -> some View {
        HStack(spacing: 8) {
            Circle()
                .fill(timer.isRunning ? Color.accentColor : Color.secondary.opacity(0.4))
                .frame(width: 8, height: 8)
                .accessibilityHidden(true)
            Text(timer.currentProject?.name ?? "No project")
                .font(.headline)
            Spacer()
            Text(timer.isRunning ? "Running" : "Stopped")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .contentTransition(.opacity)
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
        .keyboardShortcut(.defaultAction)
        .disabled(timer.isBusy)
        .accessibilityLabel(timer.isRunning ? "Stop timer" : "Start timer")
    }

    private func errorText(_ message: String) -> some View {
        Label(message, systemImage: "exclamationmark.triangle")
            .font(.callout)
            .foregroundStyle(.red)
            .fixedSize(horizontal: false, vertical: true)
    }

    private var footer: some View {
        HStack {
            Spacer()
            Button("Quit imux") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .keyboardShortcut("q")
        }
        .font(.callout)
    }
}
