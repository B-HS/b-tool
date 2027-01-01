import AppKit
import Observation
import SwiftUI
import UsageCore
import UsagePanel
import UsageProviders

@MainActor
@Observable
final class UsageTool {
    private static let demoArgument = "--demo"

    @ObservationIgnored let state: AppState
    @ObservationIgnored private var panel: DockPanelController?
    @ObservationIgnored private var wakeTask: Task<Void, Never>?
    @ObservationIgnored var onOpenAccounts: (() -> Void)?
    @ObservationIgnored var onHide: (() -> Void)?
    private(set) var isRunning = false

    init(isDemo: Bool = CommandLine.arguments.contains(demoArgument), defaults: UserDefaults = .standard) {
        if isDemo {
            state = AppState(
                catalog: DemoMode.makeCatalog(),
                repository: DemoMode.makeRepository(),
                http: DemoMode.makeHTTPClient(),
                defaults: defaults
            )
        } else {
            state = AppState(
                catalog: BuiltInProviders.makeCatalog(),
                repository: AccountRepository(
                    metadataStore: JSONAccountMetadataStore(fileURL: JSONAccountMetadataStore.defaultFileURL()),
                    credentialStore: KeychainCredentialStore()
                ),
                http: BuiltInProviders.makeHTTPClient(),
                defaults: defaults
            )
        }
    }

    func start() {
        guard !isRunning else {
            return
        }
        isRunning = true
        state.isPanelVisible = true
        state.start()
        let panel = panel ?? makePanel()
        self.panel = panel
        panel.start()
        wakeTask = Task { [weak self] in
            let wakes = NSWorkspace.shared.notificationCenter.notifications(named: NSWorkspace.didWakeNotification)
            for await _ in wakes.map({ _ in () }) {
                self?.panel?.repositionNow()
                await self?.state.refreshNow(reason: .wake)
            }
        }
    }

    func stop() {
        guard isRunning else {
            return
        }
        isRunning = false
        wakeTask?.cancel()
        wakeTask = nil
        state.stop()
        panel?.stop()
        state.setPanelOnScreen(false)
    }

    func refresh() {
        Task { await state.refreshNow(reason: .manual) }
    }

    private func makePanel() -> DockPanelController {
        let refresh: () -> Void = { [weak self] in self?.refresh() }
        let actions = PanelActions(
            selectAccount: { [weak state] id in state?.toggleSelection(id) },
            deselectAccount: { [weak state] in state?.selectedAccountID = nil },
            refreshNow: refresh,
            openAccountManager: { [weak self] in self?.onOpenAccounts?() },
            makeDetailView: { [weak state] id in
                guard let state else {
                    return AnyView(EmptyView())
                }
                return AnyView(AccountDetailContainer(appState: state, accountID: id, refreshNow: refresh))
            },
            setPanelHeightOverride: { [weak state] height in state?.setPanelHeightOverride(height) },
            setPanelHorizontalOffset: { [weak state] offset in state?.setPanelHorizontalOffset(offset) }
        )
        return DockPanelController(
            appState: state,
            widgetRegistry: PanelWidgetRegistry(widgets: [MoveHandleWidget(), AccountsPanelWidget(), ResizeHandleWidget()]),
            actions: actions,
            onHide: { [weak self] in self?.onHide?() }
        )
    }
}
