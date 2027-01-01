import SwiftUI

struct ThumbMetrics: Equatable {
    static let margin: CGFloat = 4
    private static let minimumLength: CGFloat = 28

    private(set) var length: CGFloat = 0
    private(set) var offset: CGFloat = 0
    private(set) var range: CGFloat = 0
    private(set) var travel: CGFloat = 0

    init() {}

    init(offset: CGFloat, visible: CGFloat, content: CGFloat) {
        range = max(0, content - visible)
        let track = max(0, visible - 2 * Self.margin)
        guard range > 0.5, track > 0 else {
            return
        }
        length = min(track, max(Self.minimumLength, visible / content * track))
        travel = track - length
        self.offset = (offset / range).clamped(to: 0...1) * travel
    }

    var canScroll: Bool {
        range > 0.5 && length > 0
    }
}

struct ThinScroll<Content: View>: View {
    @ViewBuilder let content: () -> Content
    @State private var metrics = ThumbMetrics()
    @State private var position = ScrollPosition()

    var body: some View {
        ScrollView(.vertical) { content() }
            .scrollIndicators(.never)
            .scrollPosition($position)
            .onScrollGeometryChange(for: ThumbMetrics.self) { geometry in
                ThumbMetrics(
                    offset: geometry.contentOffset.y + geometry.contentInsets.top,
                    visible: geometry.containerSize.height,
                    content: geometry.contentSize.height + geometry.contentInsets.top + geometry.contentInsets.bottom
                )
            } action: { _, new in
                metrics = new
            }
            .overlay(alignment: .topTrailing) {
                ScrollThumb(metrics: metrics) { position.scrollTo(y: $0) }
            }
    }
}

private struct ScrollThumb: View {
    private static let hideDelay = Duration.milliseconds(1200)

    let metrics: ThumbMetrics
    let onScroll: (CGFloat) -> Void
    @State private var isVisible = false
    @State private var isHovered = false
    @State private var dragStart: CGFloat?
    @State private var hiding: Task<Void, Never>?

    var body: some View {
        ZStack {
            if metrics.canScroll {
                thumb
            }
        }
        .onChange(of: metrics) { old, new in
            if old.offset != new.offset, old.range == new.range {
                reveal()
            }
        }
    }

    private var thumb: some View {
        let isWide = isHovered || dragStart != nil
        return RoundedRectangle(cornerRadius: Metric.thumbRadius)
            .fill(.ink.faded(isWide ? 0.55 : 0.35))
            .frame(width: isWide ? 6 : 4, height: metrics.length)
            .padding(.leading, 6)
            .padding(.trailing, 2)
            .contentShape(.rect)
            .onHover { isOver in
                isHovered = isOver
                reveal()
            }
            .gesture(
                DragGesture(minimumDistance: 0, coordinateSpace: .global)
                    .onChanged { drag in
                        let start = dragStart ?? metrics.offset
                        dragStart = start
                        let place = (start + drag.translation.height) / max(metrics.travel, 1)
                        onScroll(place.clamped(to: 0...1) * metrics.range)
                    }
                    .onEnded { _ in
                        dragStart = nil
                        reveal()
                    }
            )
            .offset(y: ThumbMetrics.margin + metrics.offset)
            .opacity(isVisible || isWide ? 1 : 0)
            .animation(.easeOut(duration: 0.15), value: isVisible)
            .accessibilityHidden(true)
    }

    private func reveal() {
        isVisible = true
        hiding?.cancel()
        hiding = Task {
            try? await Task.sleep(for: Self.hideDelay)
            if !Task.isCancelled {
                isVisible = false
            }
        }
    }
}
