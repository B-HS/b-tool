import SwiftUI

@main
struct BToolApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        Settings { EmptyView() }
            .commands {
                CommandGroup(replacing: .appSettings) {
                    Button("설정…") { appDelegate.showSettings() }.keyboardShortcut(",")
                }
            }
    }
}
