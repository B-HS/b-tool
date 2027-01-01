import AppKit

@MainActor
final class PresentationGuard {
    private var previous: NSApplication.PresentationOptions?

    func enable() {
        previous = NSApp.presentationOptions
        NSApp.presentationOptions = [
            .disableProcessSwitching,
            .disableForceQuit,
            .disableSessionTermination,
            .disableHideApplication,
            .disableAppleMenu,
            .hideDock,
            .hideMenuBar,
            .autoHideToolbar
        ]
    }

    func disable() {
        if let prev = previous {
            NSApp.presentationOptions = prev
        } else {
            NSApp.presentationOptions = []
        }
        previous = nil
    }
}
