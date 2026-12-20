import ImuxCore
import SwiftUI

/// The project at the top of the menu bar panel. Click it to unfold the project list:
/// pick a project to switch to it, or add a new one.
///
/// A switch while the timer runs keeps timing, in a new entry for the new project from
/// that moment. Start with no project picked resumes the last one, even after a restart.
struct ProjectSwitcher: View {
    let model: AppModel
    let timer: TimerService
    /// The panel opens the list itself at the start of a week.
    @Binding var isOpen: Bool
    /// True while the new project name field is showing, so the panel can stop Return
    /// from also pressing Start.
    @Binding var isAddingProject: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            header
            if isOpen {
                ProjectList(model: model, timer: timer, isAdding: $isAddingProject, close: { setOpen(false) })
                    .transition(reduceMotion ? .opacity : .opacity.combined(with: .scale(scale: 0.96, anchor: .top)))
            }
        }
        // Row fills reach into the panel's padding, so row text lines up with the timer.
        .padding(.horizontal, -Space.rowPadding)
        // Each time the panel opens, the list starts folded.
        .onDisappear {
            isOpen = false
            isAddingProject = false
        }
    }

    private var header: some View {
        Button {
            setOpen(!isOpen)
        } label: {
            HStack(spacing: 8) {
                Circle()
                    .fill(timer.isRunning ? Color.accentColor : Color.secondary.opacity(0.4))
                    .frame(width: 8, height: 8)
                Text(timer.currentProject?.name ?? "No project")
                    .font(.headline)
                    .lineLimit(1)
                Image(systemName: "chevron.down")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                    .rotationEffect(.degrees(isOpen ? 180 : 0))
                Spacer(minLength: 8)
                Text(timer.isRunning ? "Running" : "Stopped")
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .contentTransition(.opacity)
            }
        }
        .buttonStyle(PanelRowStyle())
        .help("Switch project")
        .accessibilityLabel("Switch project")
        .accessibilityValue(timer.currentProject?.name ?? "No project")
    }

    private func setOpen(_ open: Bool) {
        withAnimation(Motion.settle.reducingMotion(reduceMotion)) {
            isOpen = open
            if !open {
                isAddingProject = false
            }
        }
    }
}

/// The unfolded list: one row per project with today's hours, then New project.
private struct ProjectList: View {
    let model: AppModel
    let timer: TimerService
    @Binding var isAdding: Bool
    let close: () -> Void

    @State private var newName = ""
    @FocusState private var isNameFocused: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            if timer.suggestsProjectPick {
                Text("New week. Pick a project to start with.")
                    .font(.callout)
                    .foregroundStyle(.secondary)
                    .padding(.horizontal, Space.rowPadding)
                    .padding(.vertical, 4)
            }
            ForEach(timer.projects) { project in
                row(project)
            }
            if isAdding {
                nameField
            } else {
                newProjectButton
            }
        }
    }

    private func row(_ project: Project) -> some View {
        let isCurrent = project.id == timer.currentProjectID
        let today = timer.todayTotal(for: project.id, now: model.now)
        return Button {
            close()
            Task { await model.switchProject(to: project.id) }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "checkmark")
                    .font(.caption.weight(.semibold))
                    .frame(width: 8)
                    .opacity(isCurrent ? 1 : 0)
                Text(project.name)
                    .lineLimit(1)
                Spacer(minLength: 8)
                if today > 0 {
                    Text(DurationText.short(today))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                }
            }
        }
        .buttonStyle(PanelRowStyle())
        .disabled(timer.isBusy)
        .accessibilityLabel(project.name)
        .accessibilityValue(today > 0 ? "\(DurationText.spoken(today)) today" : "")
        .accessibilityAddTraits(isCurrent ? .isSelected : [])
    }

    private var newProjectButton: some View {
        Button {
            withAnimation(Motion.settle.reducingMotion(reduceMotion)) {
                isAdding = true
            }
        } label: {
            HStack(spacing: 8) {
                Image(systemName: "plus")
                    .font(.caption.weight(.semibold))
                    .frame(width: 8)
                Text("New project…")
            }
            .foregroundStyle(.secondary)
        }
        .buttonStyle(PanelRowStyle())
        .disabled(timer.isBusy)
        .help("Add a project and switch to it")
    }

    private var nameField: some View {
        HStack(spacing: 8) {
            Image(systemName: "plus")
                .font(.caption.weight(.semibold))
                .foregroundStyle(.secondary)
                .frame(width: 8)
                .accessibilityHidden(true)
            TextField("Project name", text: $newName)
                .textFieldStyle(.plain)
                .focused($isNameFocused)
                .onSubmit(add)
                .onExitCommand(perform: cancel)
                .accessibilityLabel("New project name")
        }
        .padding(.horizontal, Space.rowPadding)
        .frame(minHeight: Space.rowHeight)
        .background(Neutral.fill2, in: RoundedRectangle(cornerRadius: Radius.panelRow, style: .continuous))
        // After the field is in the window; asking during onAppear can be too early.
        .task { isNameFocused = true }
    }

    private func add() {
        let name = newName
        Task {
            if await model.addProject(named: name) {
                newName = ""
                close()
            }
        }
    }

    private func cancel() {
        newName = ""
        withAnimation(Motion.settle.reducingMotion(reduceMotion)) {
            isAdding = false
        }
    }
}
