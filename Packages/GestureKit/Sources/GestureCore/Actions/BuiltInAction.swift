import Foundation

public enum BuiltInActionCategory: String, Hashable, Sendable, Codable, CaseIterable {
    case tab
    case editing
    case window
    case system
    case scroll
    case mouse
    case media
    case launch
    case mode
}

/// How a physical N-finger click is rewritten in place when its gesture is bound to a click action.
public enum ClickConversion: String, Hashable, Sendable, Codable {
    case left
    case middle
    case right
    /// Left click with the Command modifier, used to open a link in a new tab.
    case commandLeft
}

/// Actions the app implements itself. `allCases` is in menu order. Raw values are persisted.
public enum BuiltInAction: String, Hashable, Sendable, Codable, CaseIterable {
    case previousTab
    case nextTab
    case newTab
    case openLinkInNewTab
    case closeTab
    case reopenClosedTab
    case selectTabAboveCursor
    case refresh
    case quit
    case hide
    case new
    case open
    case save
    case copy
    case paste
    case fullScreen
    case minimize
    case zoom
    case maximize
    case maximizeLeft
    case maximizeRight
    case maximizeTop
    case maximizeBottom
    case maximizeCenter
    case quarterTopLeft
    case quarterTopRight
    case quarterBottomLeft
    case quarterBottomRight
    case almostMaximize
    case maximizeHeight
    case enlargeWindow
    case shrinkWindow
    case centerWindow
    case moveToNextDisplay
    case moveToPreviousDisplay
    case unmaximize
    case showDesktop
    case missionControl
    case launchpad
    case applicationWindows
    case applicationSwitcher
    case scrollToTop
    case scrollToBottom
    case leftClick
    case middleClick
    case rightClick
    case playPause
    case nextTrack
    case previousTrack
    case volumeUp
    case volumeDown
    case brightnessUp
    case brightnessDown
    case launchBrowser
    case launchFinder
    case moveResize
    case autoScroll

    public var category: BuiltInActionCategory {
        switch self {
        case .previousTab, .nextTab, .newTab, .openLinkInNewTab, .closeTab, .reopenClosedTab, .selectTabAboveCursor,
             .refresh, .quit, .hide:
            .tab
        case .new, .open, .save, .copy, .paste:
            .editing
        case .fullScreen, .minimize, .zoom, .maximize, .maximizeLeft, .maximizeRight, .maximizeTop, .maximizeBottom,
             .maximizeCenter, .quarterTopLeft, .quarterTopRight, .quarterBottomLeft, .quarterBottomRight, .almostMaximize,
             .maximizeHeight, .enlargeWindow, .shrinkWindow, .centerWindow, .moveToNextDisplay, .moveToPreviousDisplay,
             .unmaximize:
            .window
        case .showDesktop, .missionControl, .launchpad, .applicationWindows, .applicationSwitcher:
            .system
        case .scrollToTop, .scrollToBottom:
            .scroll
        case .leftClick, .middleClick, .rightClick:
            .mouse
        case .playPause, .nextTrack, .previousTrack, .volumeUp, .volumeDown, .brightnessUp, .brightnessDown:
            .media
        case .launchBrowser, .launchFinder:
            .launch
        case .moveResize, .autoScroll:
            .mode
        }
    }

    /// `true` for actions that only enable a continuous mode (``TrackpadGesture/requiredAction``).
    public var isModeAction: Bool {
        category == .mode
    }

    /// In-place rewrite applied when a physical N-finger click is bound to this action.
    public var clickConversion: ClickConversion? {
        switch self {
        case .leftClick:
            .left
        case .middleClick:
            .middle
        case .rightClick:
            .right
        case .openLinkInNewTab:
            .commandLeft
        default:
            nil
        }
    }

    /// Whether the action picker offers this action for drawn characters. Characters skip actions that
    /// depend on the cursor position: tab navigation, link opening, scrolling and clicks.
    public var isOfferedForCharacterGestures: Bool {
        switch self {
        case .previousTab, .nextTab, .openLinkInNewTab, .selectTabAboveCursor, .scrollToTop, .scrollToBottom,
             .leftClick, .middleClick, .rightClick, .moveResize, .autoScroll:
            false
        default:
            true
        }
    }
}
