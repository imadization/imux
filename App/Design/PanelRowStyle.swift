import SwiftUI

/// A full-width row in the menu bar panel: no chrome at rest, a light fill on hover,
/// and a small press. No shadow, per the design rules.
struct PanelRowStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        Row(configuration: configuration)
    }

    private struct Row: View {
        let configuration: Configuration
        @State private var isHovered = false
        @Environment(\.isEnabled) private var isEnabled
        @Environment(\.accessibilityReduceMotion) private var reduceMotion

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: Radius.panelRow, style: .continuous)
            configuration.label
                .padding(.horizontal, Space.rowPadding)
                .frame(maxWidth: .infinity, minHeight: Space.rowHeight, alignment: .leading)
                .contentShape(shape)
                .background(Neutral.fill2.opacity(isHovered || configuration.isPressed ? 1 : 0), in: shape)
                .scaleEffect(configuration.isPressed && !reduceMotion ? 0.98 : 1)
                .opacity(isEnabled ? 1 : 0.5)
                .onHover { isHovered = $0 }
                .animation(Motion.quick.reducingMotion(reduceMotion), value: isHovered)
                .animation(Motion.quick.reducingMotion(reduceMotion), value: configuration.isPressed)
        }
    }
}
