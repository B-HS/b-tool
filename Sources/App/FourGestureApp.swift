import SwiftUI

@main
struct FourGestureApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate

    var body: some Scene {
        @Bindable var model = appDelegate.model
        MenuBarExtra(isInserted: $model.settings.preferences.showsMenuBarIcon) {
            MenuBarMenu(openSettings: appDelegate.showSettings)
                .environment(model)
        } label: {
            Image(systemName: model.activityStatus.menuBarSymbolName)
                .accessibilityLabel(Text(verbatim: "FourGesture"))
        }
    }
}
