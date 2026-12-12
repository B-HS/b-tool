import Foundation
import GestureCore

struct CursorApplication: Hashable, Sendable {
    static let unknown = CursorApplication(bundleIdentifier: nil, isOverFinderScrollArea: false)

    var bundleIdentifier: String?
    var isOverFinderScrollArea: Bool
}

struct ApplicationContext: Hashable, Sendable {
    private static let browsersWithOwnSwipeNavigation: Set<String> = ["com.apple.Safari", "org.mozilla.firefox"]
    private static let browserSwipeGestures: Set<GestureID> = [.trackpad(.threeSwipeLeft), .trackpad(.threeSwipeRight)]
    private static let finderScrollAreaGestures: Set<GestureID> = [.trackpad(.oneFixOneSlide)]

    var cursor = CursorApplication.unknown
    var frontmostBundleIdentifier: String?

    var excludedGestures: Set<GestureID> {
        var excluded: Set<GestureID> = []
        if cursor.isOverFinderScrollArea {
            excluded.formUnion(Self.finderScrollAreaGestures)
        }
        if let bundleIdentifier = cursor.bundleIdentifier, Self.browsersWithOwnSwipeNavigation.contains(bundleIdentifier) {
            excluded.formUnion(Self.browserSwipeGestures)
        }
        return excluded
    }
}

extension GestureRecognizerConfiguration {
    init(settings: GestureSettings, applicationContext: ApplicationContext) {
        self.init(
            settings: settings,
            cursorBundleIdentifier: applicationContext.cursor.bundleIdentifier,
            frontmostBundleIdentifier: applicationContext.frontmostBundleIdentifier
        )
        availableGestures.subtract(applicationContext.excludedGestures)
    }
}
