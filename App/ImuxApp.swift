import SwiftUI

/// imux lives in the menu bar. It has no Dock icon (LSUIElement) and, for now, no main window.
/// It starts from `main.swift`, which first makes sure no other copy is running.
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
