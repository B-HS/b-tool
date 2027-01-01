import SwiftUI
import UsageCore

public struct DockPanelRootView: View {
  @ObservedObject private var appState: AppState
  private let widgetRegistry: PanelWidgetRegistry
  private let actions: PanelActions
  private let theme: PanelTheme
  private let icons: IconRendererRegistry

  public init(
    appState: AppState,
    widgetRegistry: PanelWidgetRegistry,
    actions: PanelActions,
    theme: PanelTheme = .dock,
    icons: IconRendererRegistry = .shared
  ) {
    self.appState = appState
    self.widgetRegistry = widgetRegistry
    self.actions = actions
    self.theme = theme
    self.icons = icons
  }

  public var body: some View {
    GeometryReader { proxy in
      let model = appState.panelModel
      let context = WidgetContext(
        model: model,
        actions: actions,
        theme: theme,
        icons: icons,
        selectedAccountID: appState.selectedAccountID,
        now: Date(),
        panelHeight: proxy.size.height,
        panelHeightOverride: appState.panelHeightOverride,
        panelDockHeight: appState.dockPanelHeight,
        panelHorizontalOffset: appState.panelHorizontalOffset
      )
      let leading = widgetRegistry.widgets(in: .leading)
      let trailing = widgetRegistry.widgets(in: .trailing)
      HStack(spacing: theme.tileSpacing) {
        widgetsView(leading, context: context)
        widgetsView(widgetRegistry.widgets(in: .main), context: context)
        widgetsView(trailing, context: context)
      }
      .padding(.leading, leading.isEmpty ? theme.outerPadding : 1)
      .padding(.trailing, trailing.isEmpty ? theme.outerPadding : 1)
      .padding(.vertical, 1.5)
      .frame(width: proxy.size.width, height: proxy.size.height)
      .glassEffect(
        .clear.tint(Color.white.opacity(0.05)),
        in: RoundedRectangle(
          cornerRadius: DockGeometry.panelCornerRadius(forHeight: proxy.size.height),
          style: .continuous
        )
      )
    }
  }

  @ViewBuilder
  private func widgetsView(_ widgets: [any PanelWidget], context: WidgetContext) -> some View {
    ForEach(Array(widgets.enumerated()), id: \.element.id) { _, widget in
      widget.makeView(context: context)
    }
  }

}
