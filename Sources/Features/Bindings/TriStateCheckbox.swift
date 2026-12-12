import AppKit
import SwiftUI

struct TriStateCheckbox: NSViewRepresentable {
    let state: BindingCheckState
    let accessibilityLabel: String
    let action: () -> Void

    func makeNSView(context: Context) -> NSButton {
        let button = NSButton(checkboxWithTitle: "", target: context.coordinator, action: #selector(Coordinator.click(_:)))
        button.allowsMixedState = true
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.action = action
        context.coordinator.displayedState = buttonState
        button.state = buttonState
        button.isEnabled = context.environment.isEnabled
        button.setAccessibilityLabel(accessibilityLabel)
    }

    func makeCoordinator() -> Coordinator {
        Coordinator(action: action, displayedState: buttonState)
    }

    private var buttonState: NSControl.StateValue {
        switch state {
        case .on:
            .on
        case .off:
            .off
        case .mixed:
            .mixed
        }
    }

    @MainActor
    final class Coordinator: NSObject {
        var action: () -> Void
        var displayedState: NSControl.StateValue

        init(action: @escaping () -> Void, displayedState: NSControl.StateValue) {
            self.action = action
            self.displayedState = displayedState
        }

        @objc func click(_ sender: NSButton) {
            sender.state = displayedState
            action()
        }
    }
}
