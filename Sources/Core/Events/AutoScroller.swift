import Foundation
import GestureCore

struct AutoScrollAccumulator: Equatable {
    private var remainder = 0.0

    mutating func wholePixels(adding pixels: Double) -> Int32 {
        guard pixels.isFinite else {
            return 0
        }
        let total = remainder + pixels
        let whole = min(max(total.rounded(.towardZero), Double(Int32.min)), Double(Int32.max))
        remainder = total - whole
        return Int32(whole)
    }
}

@MainActor
final class AutoScroller: AutoScrollPerforming {
    private let input: any SyntheticInputPosting
    private let presenter: any GestureFeedbackPresenting
    private let isAccessibilityTrusted: @MainActor () -> Bool
    private var accumulator: AutoScrollAccumulator?

    init(
        input: any SyntheticInputPosting,
        presenter: any GestureFeedbackPresenting,
        isAccessibilityTrusted: @escaping @MainActor () -> Bool
    ) {
        self.input = input
        self.presenter = presenter
        self.isAccessibilityTrusted = isAccessibilityTrusted
    }

    func beginAutoScroll(from edge: SideScrollEdge) {
        guard isAccessibilityTrusted() else {
            accumulator = nil
            presenter.presentActionFailure(ActionFailure.accessibilityPermissionMissing.message)
            return
        }
        accumulator = AutoScrollAccumulator()
    }

    func autoScroll(verticalPixels: Double) {
        guard var accumulator else {
            return
        }
        let pixels = accumulator.wholePixels(adding: verticalPixels)
        self.accumulator = accumulator
        guard pixels != 0 else {
            return
        }
        input.postScroll(verticalPixels: pixels)
    }

    func endAutoScroll() {
        accumulator = nil
    }
}
