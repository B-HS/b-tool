import SwiftUI

@main
struct FourGestureApp: App {
    var body: some Scene {
        MenuBarExtra("FourGesture", systemImage: MenuBarMenu.symbolName) {
            MenuBarMenu()
        }

        Settings {
            SettingsView()
        }
    }
}
