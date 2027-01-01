import AppKit
import SwiftUI
import UsageCore

/// 패널 오른쪽 끝의 드래그 손잡이. 위아래로 끌어 패널 높이를 직접 맞추고, 더블클릭하면 자동 높이로 돌아간다.
public struct ResizeHandleWidget: PanelWidget {
  public let id = "resize-handle"
  public let slot: PanelSlot = .trailing
  public let priority = 2
  public let fixedWidth: CGFloat? = 8

  public init() {}

  public func makeView(context: WidgetContext) -> AnyView {
    AnyView(ResizeHandleView(context: context))
  }
}

struct ResizeHandleView: View {
  let context: WidgetContext
  @State private var dragStartMouseY: CGFloat?
  @State private var dragStartHeight: CGFloat?
  @State private var isHovering = false

  var body: some View {
    GeometryReader { proxy in
      let compact = proxy.size.height < 46
      ZStack {
        Capsule(style: .continuous)
          .fill(Color.primary.opacity(isHovering ? 0.62 : 0.34))
          .frame(width: 3, height: compact ? 18 : 24)
      }
      .frame(width: proxy.size.width, height: proxy.size.height)
      .contentShape(Rectangle())
    }
    .frame(width: 8)
    .onHover { isHovering = $0 }
    .gesture(
      DragGesture(minimumDistance: 0, coordinateSpace: .global)
        .onChanged { _ in
          let mouseY = NSEvent.mouseLocation.y
          if dragStartMouseY == nil {
            dragStartMouseY = mouseY
            dragStartHeight = context.panelHeight
          }
          guard let startY = dragStartMouseY, let startHeight = dragStartHeight else { return }
          let delta = mouseY - startY
          guard abs(delta) >= 2 else { return }
          let maxHeight = max(24, context.panelDockHeight > 0 ? context.panelDockHeight : 200)
          let target = startHeight - delta
          if target >= maxHeight - 0.25 {
            // Dock 높이에 닿으면 자동으로 Sync 모드로 돌아간다.
            context.actions.setPanelHeightOverride(nil)
          } else {
            context.actions.setPanelHeightOverride(min(max(target, 24), maxHeight))
          }
        }
        .onEnded { _ in
          dragStartMouseY = nil
          dragStartHeight = nil
        }
    )
    .simultaneousGesture(
      TapGesture(count: 2).onEnded {
        context.actions.setPanelHeightOverride(nil)
      }
    )
    .help(String(localized: "아래로 드래그하면 패널이 아래로 늘어나고 위로 드래그하면 줄어듭니다. 더블클릭하면 자동 높이로 돌아갑니다."))
  }
}
