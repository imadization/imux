import ImuxCore
import SwiftUI

/// What sits in the menu bar: the idle icon when stopped, the running icon and
/// hours and minutes (for example 2:14) while the timer runs.
struct MenuBarLabel: View {
    let model: AppModel

    var body: some View {
        if model.isRunning {
            HStack(spacing: 4) {
                Image("MenuBarRunning")
                Text(DurationText.hoursMinutes(model.elapsed))
                    .monospacedDigit()
            }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("imux, timer running, \(DurationText.spoken(model.elapsed))")
        } else {
            Image("MenuBarIdle")
                .accessibilityLabel("imux, timer stopped")
        }
    }
}
