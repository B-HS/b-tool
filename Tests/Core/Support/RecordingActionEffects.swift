import CoreGraphics
import GestureCore
@testable import FourGesture

@MainActor
final class RecordingActionEffects: SyntheticInputPosting, WindowControlling, SystemCommandPerforming,
    GestureFeedbackPresenting {
    enum Call: Equatable {
        case postKeys(KeyCombination)
        case postMediaKey(MediaKey)
        case postClick(ClickConversion)
        case postLeftButtonRelease
        case postScroll(Int32)
        case moveCursor(CGPoint)
        case activateWindowUnderCursor
        case toggleFullScreen(WindowTarget)
        case minimize(WindowTarget)
        case zoom(WindowTarget)
        case place(WindowPlacement, WindowTarget)
        case restorePlacement(WindowTarget)
        case closeAllWindows(String)
        case selectTabUnderCursor
        case send(SystemCommand)
        case launchApplication(ApplicationIdentity)
        case launchDefaultBrowser
        case openFile(String)
        case runScript(String)
        case openURL(String)
        case showWindowManipulation(WindowManipulationMode, CGPoint)
        case moveWindowManipulationIndicator(CGPoint)
        case hideWindowManipulation
        case presentActionFailure(String)
        case cancelWindowManipulation
    }

    var activatesWindow = true
    var togglesFullScreen = true
    var systemFailure: ActionFailure?
    private(set) var calls: [Call] = []

    func recordCancel() {
        calls.append(.cancelWindowManipulation)
    }

    func postKeys(_ combination: KeyCombination) {
        calls.append(.postKeys(combination))
    }

    func postMediaKey(_ mediaKey: MediaKey) {
        calls.append(.postMediaKey(mediaKey))
    }

    func postClick(_ click: ClickConversion) {
        calls.append(.postClick(click))
    }

    func postLeftButtonRelease() {
        calls.append(.postLeftButtonRelease)
    }

    func postScroll(verticalPixels: Int32) {
        calls.append(.postScroll(verticalPixels))
    }

    func moveCursor(to location: CGPoint) {
        calls.append(.moveCursor(location))
    }

    func activateWindowUnderCursor() -> Bool {
        calls.append(.activateWindowUnderCursor)
        return activatesWindow
    }

    func toggleFullScreen(_ target: WindowTarget) -> Bool {
        calls.append(.toggleFullScreen(target))
        return togglesFullScreen
    }

    func minimize(_ target: WindowTarget) {
        calls.append(.minimize(target))
    }

    func zoom(_ target: WindowTarget) {
        calls.append(.zoom(target))
    }

    func place(_ placement: WindowPlacement, _ target: WindowTarget) {
        calls.append(.place(placement, target))
    }

    func restorePlacement(_ target: WindowTarget) {
        calls.append(.restorePlacement(target))
    }

    func closeAllWindows(ofApplication bundleIdentifier: String) {
        calls.append(.closeAllWindows(bundleIdentifier))
    }

    func selectTabUnderCursor() {
        calls.append(.selectTabUnderCursor)
    }

    func send(_ command: SystemCommand) throws(ActionFailure) {
        calls.append(.send(command))
        try throwSystemFailure()
    }

    func launchApplication(_ application: ApplicationIdentity) throws(ActionFailure) {
        calls.append(.launchApplication(application))
        try throwSystemFailure()
    }

    func launchDefaultBrowser() throws(ActionFailure) {
        calls.append(.launchDefaultBrowser)
        try throwSystemFailure()
    }

    func openFile(atPath path: String) throws(ActionFailure) {
        calls.append(.openFile(path))
        try throwSystemFailure()
    }

    func runScript(atPath path: String) async throws(ActionFailure) {
        calls.append(.runScript(path))
        try throwSystemFailure()
    }

    func openURL(_ address: String) throws(ActionFailure) {
        calls.append(.openURL(address))
        try throwSystemFailure()
    }

    func present(_ event: CharacterDrawingEvent) {}

    func showWindowManipulation(_ mode: WindowManipulationMode, at location: CGPoint) {
        calls.append(.showWindowManipulation(mode, location))
    }

    func moveWindowManipulationIndicator(to location: CGPoint) {
        calls.append(.moveWindowManipulationIndicator(location))
    }

    func hideWindowManipulation() {
        calls.append(.hideWindowManipulation)
    }

    func presentActionFailure(_ message: String) {
        calls.append(.presentActionFailure(message))
    }

    private func throwSystemFailure() throws(ActionFailure) {
        if let systemFailure {
            throw systemFailure
        }
    }
}

@MainActor
final class RecordingManipulatedWindow: ManipulatedWindowAccessing {
    static let primaryScreenHeight: CGFloat = 1000

    var cursorLocation = CGPoint.zero
    var windowFrame: CGRect?
    var manipulableModes: Set<WindowManipulationMode> = [.move, .resize]
    var minimumSize = CGSize.zero
    var refusesChanges = false
    private(set) var isGrabbed = false
    private(set) var moves: [CGPoint] = []
    private(set) var resizes: [CGSize] = []

    var grabbedWindowFrame: CGRect? {
        isGrabbed ? windowFrame : nil
    }

    func grabWindowUnderCursor(for mode: WindowManipulationMode) -> CGRect? {
        guard let windowFrame, manipulableModes.contains(mode) else {
            return nil
        }
        isGrabbed = true
        return windowFrame
    }

    func canManipulateGrabbedWindow(in mode: WindowManipulationMode) -> Bool {
        isGrabbed && manipulableModes.contains(mode)
    }

    func moveGrabbedWindow(to origin: CGPoint) -> Bool {
        guard isGrabbed, !refusesChanges else {
            return false
        }
        moves.append(origin)
        windowFrame?.origin = origin
        return true
    }

    func resizeGrabbedWindow(to size: CGSize) -> CGSize? {
        guard isGrabbed, !refusesChanges else {
            return nil
        }
        resizes.append(size)
        let acceptedSize = CGSize(width: max(size.width, minimumSize.width), height: max(size.height, minimumSize.height))
        windowFrame?.size = acceptedSize
        return acceptedSize
    }

    func releaseGrabbedWindow() {
        isGrabbed = false
    }

    func indicatorLocation(forCursorAt location: CGPoint) -> CGPoint {
        ScreenCoordinates.appKitPoint(fromDisplayPoint: location, primaryScreenHeight: Self.primaryScreenHeight)
    }
}
