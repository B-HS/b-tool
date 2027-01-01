import SwiftUI
import UsageCore
import UsagePanel

struct UsagePage: View {
    enum Tab: CaseIterable {
        case accounts
        case panel
    }

    let tool: UsageTool
    @State var tab = Tab.accounts

    var body: some View {
        VStack(spacing: 0) {
            PageTabs(choices: [Choice(.accounts, "계정"), Choice(.panel, "패널")], selection: $tab)
            switch tab {
            case .accounts: UsageAccountsTab(tool: tool, state: tool.state)
            case .panel: UsagePanelTab(tool: tool, state: tool.state)
            }
        }
    }
}

private struct UsageAccountsTab: View {
    let tool: UsageTool
    @ObservedObject var state: AppState
    @State private var editor: AccountEditorMode?
    @State private var deleted: ProviderAccount?

    var body: some View {
        PageScroll {
            if let error = state.lastAccountError {
                Notice(.failure, .verbatim(error))
            }
            ForEach(state.providerDescriptors) { provider in
                section(provider)
            }
        }
        .sheet(item: $editor) { AccountEditorView(state: state, mode: $0) }
        .alert("계정을 지울까요?", isPresented: Binding { deleted != nil } set: { if !$0 { deleted = nil } }, presenting: deleted) { account in
            Button("지우기", role: .destructive) { state.deleteAccount(account) }
            Button("취소", role: .cancel) {}
        } message: { account in
            Text("\(account.label) 계정과 키체인에 저장한 키를 지웁니다. 되돌릴 수 없습니다.")
        }
    }

    private func section(_ provider: ProviderDescriptor) -> some View {
        let accounts = state.accounts.filter { $0.providerID == provider.id }
        return SettingsSection(.verbatim(provider.displayName), count: accounts.count) {
            ForEach(accounts) { row($0) }
            SettingsRow("계정 추가", hint: .verbatim(provider.summary)) {
                Button("추가…") { editor = .add(provider.id) }.buttonStyle(.box())
            }
        }
    }

    private func row(_ account: ProviderAccount) -> some View {
        let card = state.card(for: account.id)
        return SettingsRow(.verbatim(account.label), hint: .verbatim(AccountStatus.text(for: account, card: card))) {
            HStack(spacing: Metric.gap) {
                if account.isEnabled, card?.usage.failure != nil {
                    Image(systemName: "exclamationmark.triangle").font(.system(size: 12)).foregroundStyle(.warning)
                }
                IconButton("계정 편집", symbol: "pencil") { edit(account) }
                IconButton("계정 지우기", symbol: "trash") { deleted = account }
                Toggle(isOn: Binding { account.isEnabled } set: { state.setAccountEnabled(account, isEnabled: $0) }) {
                    Text("패널에 보기")
                }
                .toggleStyle(.bareSwitch)
            }
        }
    }

    private func edit(_ account: ProviderAccount) {
        do {
            editor = .edit(account, try state.credentials(for: account))
        } catch {
            state.reportAccountError(String(localized: "저장한 키를 읽지 못했습니다: \(userMessage(error))"))
        }
    }
}

private enum AccountStatus {
    private static let shownMetricCount = 3

    static func text(for account: ProviderAccount, card: AccountCardModel?) -> String {
        guard account.isEnabled else {
            return String(localized: "패널에서 숨김")
        }
        if let failure = card?.usage.failure {
            return failure.message
        }
        guard let snapshot = card?.usage.snapshot else {
            return card?.isLoading == true ? String(localized: "확인하는 중") : String(localized: "아직 확인하지 않음")
        }
        let metrics = snapshot.metrics.filter { $0.usedFraction != nil }.prefix(shownMetricCount)
            .map { "\($0.title) \(UsageFormatter.percent($0.usedFraction))" }
        let parts = [snapshot.planName].compactMap(\.self) + metrics
        return parts.isEmpty ? String(localized: "보여 줄 한도 정보가 없습니다.") : parts.joined(separator: " · ")
    }
}

private struct UsagePanelTab: View {
    let tool: UsageTool
    @ObservedObject var state: AppState
    @Environment(ToolHub.self) private var hub

    var body: some View {
        PageScroll {
            if tool.isRunning, let status = state.dockPlacementStatus {
                Notice(status.usesPreciseDockFrame ? .success : .warning, .verbatim(status.summary)) {
                    if !status.isAccessibilityTrusted {
                        Button("권한 열기") { hub.route = .permissions }.buttonStyle(.box())
                    }
                }
            }
            SettingsSection("위치") {
                SettingsRow("Dock 의 어느 쪽") {
                    Segments("Dock 의 어느 쪽", selection: $state.panelSide, choices: [
                        Choice(.auto, "자동"), Choice(.left, "왼쪽"), Choice(.right, "오른쪽"),
                    ])
                    .fixedSize()
                }
                SettingsToggle(
                    "Dock 높이에 맞추기",
                    isOn: Binding { state.isHeightSynced } set: { state.setHeightSynced($0) }
                )
                if state.panelHorizontalOffset != 0 {
                    SettingsRow("끌어서 옮긴 위치") {
                        Button("되돌리기") { state.setPanelHorizontalOffset(0) }.buttonStyle(.box())
                    }
                }
            }
            SettingsSection("보기") {
                SettingsSlider(
                    "불투명도",
                    value: Binding { state.panelOpacity } set: { state.setPanelOpacity($0) },
                    in: 0.4...1,
                    valueText: state.panelOpacity.formatted(.percent.precision(.fractionLength(0)))
                )
            }
            SettingsSection("새로고침") {
                SettingsRow("간격") {
                    Segments("간격", selection: Binding { state.refreshInterval } set: { state.setRefreshInterval($0) }, choices: [
                        Choice(30, "30초"), Choice(60, "1분"), Choice(300, "5분"),
                    ])
                    .fixedSize()
                }
                SettingsRow("지금 확인하기", hint: lastRefresh) {
                    Button("새로고침", action: tool.refresh).buttonStyle(.box()).disabled(state.isRefreshing || !tool.isRunning)
                }
            }
        }
    }

    private var lastRefresh: LocalizedStringResource? {
        state.lastRefreshAt.map { "마지막 확인 \($0.formatted(date: .omitted, time: .standard))" }
    }
}
