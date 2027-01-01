import SwiftUI

extension View {
    func hubEnvironment(_ hub: ToolHub) -> some View {
        environment(hub)
            .environment(hub.hotkeys)
            .environment(hub.gestures)
            .tint(Tone.strong.color)
    }
}
