import AppKit
import SwiftUI
import SwitcherKit

private struct CellFrameKey: PreferenceKey {
    static let defaultValue: [WindowID: CGRect] = [:]

    static func reduce(value: inout [WindowID: CGRect], nextValue: () -> [WindowID: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

struct SwitcherView: View {
    private static let gridSpace = "grid"
    private static let scrollDuration = 0.16
    private static let marqueeThreshold: CGFloat = 8

    @Bindable var model: SwitcherViewModel
    @State private var cellFrames: [WindowID: CGRect] = [:]
    @State private var marquee: CGRect?

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                LazyVGrid(columns: columns, spacing: 0) {
                    ForEach(Array(model.windows.enumerated()), id: \.element.id) { index, window in
                        cell(index: index, window: window).id(window.id)
                    }
                }
                .coordinateSpace(name: Self.gridSpace)
                .overlay(alignment: .topLeading) { marqueeOverlay }
                .onPreferenceChange(CellFrameKey.self) { frames in
                    MainActor.assumeIsolated { cellFrames = frames }
                }
                .simultaneousGesture(marqueeGesture)
            }
            .scrollIndicators(.never)
            .onChange(of: model.selectedIndex) { _, index in
                guard model.windows.indices.contains(index) else {
                    return
                }
                withAnimation(model.animationEnabled ? .easeOut(duration: Self.scrollDuration) : nil) {
                    proxy.scrollTo(model.windows[index].id)
                }
            }
        }
        .padding(Metric.line)
        .background(.sidebar)
        .overlay { Rectangle().strokeBorder(.border) }
    }

    private var columns: [GridItem] {
        Array(repeating: GridItem(.fixed(model.cellSize.width), spacing: 0), count: max(1, model.columns))
    }

    private func cell(index: Int, window: WindowState) -> some View {
        SwitcherCell(
            window: window,
            image: model.thumbnails.images[window.id],
            icon: IconProvider.shared.icon(for: window.pid),
            spaceIndex: window.spaceIDs.first.flatMap { model.spaceIndexes[$0] },
            isSelected: index == model.selectedIndex,
            isMarked: model.multiSelected.contains(window.id),
            appearance: model.appearance,
            size: model.cellSize,
            onClose: { model.onCloseWindow?(window.id) },
            onMinimize: { model.onMinimizeWindow?(window.id) },
            onFullscreen: { model.onFullscreenWindow?(window.id) }
        )
        .background(GeometryReader { geometry in
            Color.clear.preference(key: CellFrameKey.self, value: [window.id: geometry.frame(in: .named(Self.gridSpace))])
        })
        .onContinuousHover { phase in
            if case .active = phase {
                model.onHover?(index)
            }
        }
        .onTapGesture {
            let isAdditive = !NSEvent.modifierFlags.isDisjoint(with: [.command, .shift])
            model.onClick?(index, isAdditive)
        }
        .contextMenu { contextMenu(for: window.id) }
    }

    @ViewBuilder
    private func contextMenu(for id: WindowID) -> some View {
        let targets = model.contextTargets(for: id)
        if targets.count > 1 {
            Button("창 \(targets.count)개 닫기") { model.onContext?(.close, targets) }
            Button("창 \(targets.count)개 최소화") { model.onContext?(.minimize, targets) }
            Divider()
            Button("고른 앱 종료") { model.onContext?(.quitApp, targets) }
        } else {
            Button("이 창으로 이동") { model.onContext?(.focus, targets) }
            Divider()
            Button("창 닫기") { model.onContext?(.close, targets) }
            Button("최소화") { model.onContext?(.minimize, targets) }
            Divider()
            Button("앱 종료") { model.onContext?(.quitApp, targets) }
        }
    }

    @ViewBuilder
    private var marqueeOverlay: some View {
        if let marquee {
            Rectangle()
                .fill(Tone.selection)
                .overlay { Rectangle().strokeBorder(.signal) }
                .frame(width: marquee.width, height: marquee.height)
                .offset(x: marquee.minX, y: marquee.minY)
                .allowsHitTesting(false)
        }
    }

    private var marqueeGesture: some Gesture {
        DragGesture(minimumDistance: Self.marqueeThreshold, coordinateSpace: .named(Self.gridSpace))
            .onChanged { drag in
                guard model.multiSelectEnabled else {
                    return
                }
                let area = CGRect(origin: drag.startLocation, size: .zero).union(CGRect(origin: drag.location, size: .zero))
                marquee = area
                model.onMarquee?(Set(cellFrames.filter { $0.value.intersects(area) }.keys))
            }
            .onEnded { _ in marquee = nil }
    }
}

private struct SwitcherCell: View {
    private static let titleIconSize: CGFloat = 16
    private static let placeholderIconSize: CGFloat = 48

    let window: WindowState
    let image: NSImage?
    let icon: NSImage?
    let spaceIndex: Int?
    let isSelected: Bool
    let isMarked: Bool
    let appearance: AppearanceSettings
    let size: CGSize
    let onClose: () -> Void
    let onMinimize: () -> Void
    let onFullscreen: () -> Void
    @State private var isHovered = false

    var body: some View {
        content
            .frame(width: size.width, height: size.height)
            .background(isSelected ? Tone.muted : .card)
            .overlay(alignment: .trailing) { Hairline(isVertical: true) }
            .overlay(alignment: .bottom) { Hairline() }
            .overlay {
                if isSelected || isMarked {
                    Rectangle().strokeBorder(isMarked ? Tone.signal : .ink, lineWidth: Metric.line)
                }
            }
            .overlay(alignment: .topTrailing) {
                if isHovered {
                    controls
                }
            }
            .contentShape(.rect)
            .onHover { isHovered = $0 }
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: titleText))
            .accessibilityAddTraits(isSelected ? [.isButton, .isSelected] : .isButton)
    }

    @ViewBuilder
    private var content: some View {
        switch appearance.style {
        case .thumbnails:
            VStack(spacing: 0) {
                titleRow.frame(height: Layout.titleHeight)
                Hairline()
                preview
            }
        case .appIcons:
            VStack(spacing: 0) {
                iconView(size: min(size.width, size.height - Layout.titleHeight) * 0.6)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                title.padding(.horizontal, Metric.gap).frame(height: Layout.titleHeight)
            }
        case .titles:
            titleRow.frame(maxHeight: .infinity)
        }
    }

    private var titleRow: some View {
        HStack(spacing: 6) {
            iconView(size: Self.titleIconSize)
            title.frame(maxWidth: .infinity, alignment: .leading)
            badges
        }
        .padding(.horizontal, Metric.gap)
    }

    private var title: some View {
        Text(verbatim: titleText)
            .text(.note, isSelected ? .semibold : .medium)
            .lineLimit(1)
            .truncationMode(truncationMode)
            .foregroundStyle(isSelected ? Tone.ink : .mutedInk)
    }

    @ViewBuilder
    private var badges: some View {
        if appearance.showStatusIcons, let status {
            Image(systemName: status.symbol)
                .font(.system(size: 10, weight: .medium))
                .foregroundStyle(.mutedInk)
                .help(Text(status.label))
        }
        if let spaceIndex {
            Text(spaceIndex, format: .number).text(.micro, .medium, .mono).foregroundStyle(.mutedInk)
        }
    }

    private var status: (symbol: String, label: LocalizedStringResource)? {
        if window.isAppEntry {
            return ("moon", "열린 창 없음")
        }
        if window.isMinimized {
            return ("arrow.down.to.line", "최소화됨")
        }
        if window.isHidden {
            return ("eye.slash", "가려짐")
        }
        return window.isFullscreen ? ("arrow.up.left.and.arrow.down.right", "전체 화면") : nil
    }

    private var preview: some View {
        Group {
            if let image {
                Image(nsImage: image).resizable().aspectRatio(contentMode: .fit).padding(6)
            } else {
                iconView(size: Self.placeholderIconSize)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Tone.background)
        .clipped()
    }

    @ViewBuilder
    private func iconView(size: CGFloat) -> some View {
        if let icon {
            Image(nsImage: icon).resizable().frame(width: size, height: size)
        } else {
            Image(systemName: "app").frame(width: size, height: size).foregroundStyle(.mutedInk)
        }
    }

    private var controls: some View {
        HStack(spacing: 0) {
            if !window.isMinimized, !window.isAppEntry {
                control("minus", label: "최소화", action: onMinimize)
                Hairline(isVertical: true)
                control(
                    window.isFullscreen ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                    label: window.isFullscreen ? "전체 화면 끝내기" : "전체 화면",
                    action: onFullscreen
                )
                Hairline(isVertical: true)
            }
            control("xmark", label: window.isAppEntry ? "앱 종료" : "창 닫기", action: onClose)
        }
        .frame(height: Layout.titleHeight)
        .background(.popover)
        .overlay(alignment: .leading) { Hairline(isVertical: true) }
        .overlay(alignment: .bottom) { Hairline() }
        .padding(.trailing, Metric.line)
    }

    private func control(_ symbol: String, label: LocalizedStringResource, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Hovering { isHovered in
                Image(systemName: symbol)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(isHovered ? Tone.ink : .mutedInk)
                    .frame(width: Layout.titleHeight)
                    .frame(maxHeight: .infinity)
                    .background(isHovered ? Tone.muted : .clear)
                    .contentShape(.rect)
            }
        }
        .buttonStyle(.plain)
        .help(Text(label))
        .accessibilityLabel(Text(label))
    }

    private var titleText: String {
        if appearance.maskTitles {
            return window.appName
        }
        switch appearance.showTitles {
        case .windowTitle:
            return window.displayTitle
        case .appName:
            return window.appName
        case .appNameAndWindowTitle:
            return window.title.isEmpty ? window.appName : "\(window.appName) — \(window.title)"
        }
    }

    private var truncationMode: Text.TruncationMode {
        switch appearance.titleTruncation {
        case .start: .head
        case .middle: .middle
        case .end: .tail
        }
    }
}
