import AppKit
import SwiftUI
import UsageCore

/// 패널 왼쪽 끝의 좌우 이동 손잡이. 세로 막대 양옆 영역을 잡고 드래그해 패널을 좌우로 옮긴다.
/// 더블클릭하면 Dock 옆 기본 위치로 돌아간다.
public struct MoveHandleWidget: PanelWidget {
  public let id = "move-handle"
  public let slot: PanelSlot = .leading
  public let priority = 0
  public let fixedWidth: CGFloat? = 10

  public init() {}

  public func makeView(context: WidgetContext) -> AnyView {
    AnyView(MoveHandleView(context: context))
  }
}

struct MoveHandleView: View {
  let context: WidgetContext
  @State private var dragStartMouseX: CGFloat?
  @State private var dragStartOffset: CGFloat?
  @State private var isHovering = false

  var body: some View {
    GeometryReader { proxy in
      let compact = proxy.size.height < 46
      Capsule(style: .continuous)
        .fill(Color.primary.opacity(isHovering ? 0.78 : 0.55))
        .frame(width: 2, height: compact ? 18 : 22)
        .frame(width: proxy.size.width, height: proxy.size.height)
        .contentShape(Rectangle())
    }
    .frame(width: 10)
    .onHover { isHovering = $0 }
    .gesture(
      DragGesture(minimumDistance: 0, coordinateSpace: .global)
        .onChanged { _ in
          let mouseX = NSEvent.mouseLocation.x
          if dragStartMouseX == nil {
            dragStartMouseX = mouseX
            dragStartOffset = context.panelHorizontalOffset
          }
          guard let startX = dragStartMouseX, let startOffset = dragStartOffset else { return }
          let delta = mouseX - startX
          guard abs(delta) >= 2 else { return }
          context.actions.setPanelHorizontalOffset(startOffset + delta)
        }
        .onEnded { _ in
          dragStartMouseX = nil
          dragStartOffset = nil
        }
    )
    .simultaneousGesture(
      TapGesture(count: 2).onEnded {
        context.actions.setPanelHorizontalOffset(0)
      }
    )
    .help(String(localized: "좌우로 드래그해 패널 위치를 옮깁니다. 더블클릭하면 Dock 옆 기본 위치로 돌아갑니다."))
  }
}
