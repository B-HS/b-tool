import CoreGraphics
import Foundation
import GestureCore

enum WindowTarget: Hashable, Sendable {
    case underCursor
    case frontmost
}

enum WindowPlacement: Hashable, Sendable {
    case maximized
    case leftHalf
    case rightHalf
}

@MainActor
protocol WindowControlling: AnyObject {
    func activateWindowUnderCursor() -> Bool
    func toggleFullScreen(_ target: WindowTarget) -> Bool
    func minimize(_ target: WindowTarget)
    func zoom(_ target: WindowTarget)
    func place(_ placement: WindowPlacement, _ target: WindowTarget)
    func restorePlacement(_ target: WindowTarget)
    func closeAllWindows(ofApplication bundleIdentifier: String)
    func selectTabUnderCursor()
}

@MainActor
protocol ManipulatedWindowAccessing: AnyObject {
    var cursorLocation: CGPoint { get }
    var grabbedWindowFrame: CGRect? { get }
    func grabWindowUnderCursor(for mode: WindowManipulationMode) -> CGRect?
    func canManipulateGrabbedWindow(in mode: WindowManipulationMode) -> Bool
    func moveGrabbedWindow(to origin: CGPoint) -> Bool
    func resizeGrabbedWindow(to size: CGSize) -> CGSize?
    func releaseGrabbedWindow()
    func indicatorLocation(forCursorAt location: CGPoint) -> CGPoint
}
