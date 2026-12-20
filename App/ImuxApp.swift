import SwiftUI

/// imux lives in the menu bar. It has no Dock icon (LSUIElement) and, for now, no main window.
@main
struct ImuxApp: App {
    @State private var model = AppModel()

    var body: some Scene {
        MenuBarExtra {
            MenuPanel(model: model)
        } label: {
            MenuBarLabel(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}
