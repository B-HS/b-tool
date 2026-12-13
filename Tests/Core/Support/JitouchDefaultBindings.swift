import GestureCore

extension GestureBindingTable where Gesture == TrackpadGesture {
    static var jitouchDefaults: GestureBindingTable<TrackpadGesture> {
        GestureBindingTable(global: [
            .oneFixLeftTap: GestureBinding(.builtIn(.previousTab)),
            .oneFixRightTap: GestureBinding(.builtIn(.nextTab)),
            .oneFixOneSlide: GestureBinding(.builtIn(.moveResize)),
            .oneFixTwoSlideDown: GestureBinding(.builtIn(.closeTab)),
            .oneFixPressTwoSlideDown: GestureBinding(.builtIn(.quit)),
            .twoFixIndexDoubleTap: GestureBinding(.builtIn(.refresh)),
            .threeFingerTap: GestureBinding(.builtIn(.middleClick)),
            .pinkyToIndex: GestureBinding(.builtIn(.zoom)),
            .indexToPinky: GestureBinding(.builtIn(.minimize)),
        ])
    }
}

extension GestureBindingTable where Gesture == CharacterGesture {
    static var jitouchDefaults: GestureBindingTable<CharacterGesture> {
        GestureBindingTable(global: [
            .b: GestureBinding(.builtIn(.launchBrowser)),
            .f: GestureBinding(.builtIn(.launchFinder)),
            .n: GestureBinding(.builtIn(.new)),
            .o: GestureBinding(.builtIn(.open)),
            .s: GestureBinding(.builtIn(.save)),
            .t: GestureBinding(.builtIn(.newTab)),
            .up: GestureBinding(.builtIn(.copy)),
            .down: GestureBinding(.builtIn(.paste)),
            .left: GestureBinding(.builtIn(.maximizeLeft)),
            .right: GestureBinding(.builtIn(.maximizeRight)),
            .slashUp: GestureBinding(.builtIn(.maximize)),
            .slashDown: GestureBinding(.builtIn(.unmaximize)),
        ])
    }
}

extension GestureSettings {
    static var jitouchDefaults: GestureSettings {
        GestureSettings(trackpadBindings: .jitouchDefaults, characterBindings: .jitouchDefaults)
    }
}
