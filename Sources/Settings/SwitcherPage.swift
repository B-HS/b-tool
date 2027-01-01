import GestureCore
import SwiftUI
import SwitcherKit
import UniformTypeIdentifiers

struct SwitcherPage: View {
    enum Tab: CaseIterable {
        case general
        case appearance
        case input
        case hidden
        case advanced
    }

    let tool: SwitcherTool
    @Environment(ToolHub.self) private var hub
    @State var tab = Tab.general

    var body: some View {
        VStack(spacing: 0) {
            PageTabs(choices: [
                Choice(.general, "일반"), Choice(.appearance, "모양"), Choice(.input, "조작"), Choice(.hidden, "숨길 앱"),
                Choice(.advanced, "고급"),
            ], selection: $tab)
            if hub.permission.state == .notGranted {
                Notice(.warning, "손쉬운 사용 권한이 있어야 창을 전환할 수 있습니다.") {
                    Button("권한 열기") { hub.route = .permissions }.buttonStyle(.box())
                }
            }
            switch tab {
            case .general: SwitcherGeneralTab(store: tool.store)
            case .appearance: SwitcherAppearanceTab(store: tool.store)
            case .input: SwitcherInputTab(store: tool.store)
            case .hidden: SwitcherHiddenAppsTab(store: tool.store)
            case .advanced: SwitcherAdvancedTab(tool: tool)
            }
        }
    }
}

private struct SwitcherGeneralTab: View {
    let store: PreferenceStore

    var body: some View {
        PageScroll {
            SettingsSection("단축키") {
                ForEach(store.settings.profiles) { profile in
                    SettingsRow(profile.title, hint: profile.summary) {
                        HStack(spacing: 12) {
                            ShortcutField(
                                label: profile.title,
                                text: profile.triggerText,
                                requiresModifier: true,
                                onRecord: { shortcut in
                                    update(profile) {
                                        $0.holdModifiers = ModifierFlags(
                                            rawValue: NSEvent.ModifierFlags(carbonModifiers: shortcut.modifiers).rawValue
                                        )
                                        $0.nextKey = UInt16(shortcut.keyCode)
                                    }
                                }
                            )
                            Toggle(isOn: Binding { profile.enabled } set: { isOn in update(profile) { $0.enabled = isOn } }) {
                                Text(profile.title)
                            }
                            .toggleStyle(.bareSwitch)
                        }
                    }
                }
                SettingsFootnote("보조키를 누른 채 다음 창으로 넘기고, 떼면 그 창으로 갑니다. 스페이스를 누르면 마우스로 고를 수 있게 열려 있습니다.")
            }
            SettingsSection("창 목록") {
                SettingsRow("나오는 화면") {
                    Segments("나오는 화면", selection: store.binding(\.general.showOnScreen), choices: [
                        Choice(.includingMouse, "커서가 있는 화면"), Choice(.active, "쓰고 있는 화면"), Choice(.includingMenubar, "주 화면"),
                    ])
                    .fixedSize()
                }
                SettingsToggle("창이 없는 앱도 보기", isOn: store.binding(\.general.showBackgroundApps))
                SettingsToggle(
                    "마지막 창을 닫으면 앱 종료",
                    hint: "창 전환에서 닫을 때만 적용합니다. Finder 는 종료하지 않습니다.",
                    isOn: store.binding(\.general.quitAppWhenLastWindowCloses)
                )
            }
        }
    }

    private func update(_ profile: ShortcutProfile, _ change: (inout ShortcutProfile) -> Void) {
        store.update { settings in
            if let index = settings.profiles.firstIndex(where: { $0.id == profile.id }) {
                change(&settings.profiles[index])
            }
        }
    }
}

private extension ShortcutProfile {
    var title: LocalizedStringResource {
        switch filter.appsToShow {
        case .all: "모든 창"
        case .active: "지금 앱의 창"
        case .nonActive: "다른 앱의 창"
        }
    }

    var summary: LocalizedStringResource {
        switch filter.appsToShow {
        case .all: "열려 있는 모든 앱의 창을 최근에 쓴 순서로 보여 줍니다."
        case .active: "앞에 있는 앱의 창끼리만 오갑니다."
        case .nonActive: "앞에 있는 앱을 뺀 나머지 창을 보여 줍니다."
        }
    }
}

private struct SwitcherAppearanceTab: View {
    private static let cellHeightRange = 80.0...600.0
    private static let columnRange = 0...12

    let store: PreferenceStore
    @Environment(ToolHub.self) private var hub

    var body: some View {
        let appearance = store.settings.appearance
        PageScroll {
            SettingsSection("보기") {
                SettingsRow("표시 방식") {
                    Segments("표시 방식", selection: store.binding(\.appearance.style), choices: [
                        Choice(.thumbnails, "미리보기"), Choice(.appIcons, "아이콘"), Choice(.titles, "제목"),
                    ])
                    .fixedSize()
                }
                if appearance.style == .thumbnails, !hub.privacy.hasScreenRecording {
                    Notice(.info, "화면 기록 권한이 있어야 미리보기가 나옵니다.") {
                        Button("허용하기") { hub.privacy.requestScreenRecording() }.buttonStyle(.box())
                    }
                }
                SettingsRow("크기") {
                    Segments("크기", selection: store.binding(\.appearance.size), choices: [
                        Choice(.small, "작게"), Choice(.medium, "보통"), Choice(.large, "크게"), Choice(.auto, "자동"),
                        Choice(.manual, "직접"),
                    ])
                    .fixedSize()
                }
                if appearance.size == .manual {
                    SettingsSlider(
                        "칸 높이",
                        value: Binding {
                            Double(appearance.manualCellHeight)
                        } set: { height in
                            store.update { $0.appearance.manualCellHeight = Int(height) }
                        },
                        in: Self.cellHeightRange,
                        step: 10,
                        valueText: "\(appearance.manualCellHeight)"
                    )
                }
                if appearance.style != .titles {
                    SettingsRow("한 줄에 놓는 수") {
                        SelectBox("한 줄에 놓는 수", selection: store.binding(\.appearance.columns), choices: Self.columnRange.map {
                            Choice($0, $0 == 0 ? "자동" : .verbatim("\($0)"))
                        })
                    }
                }
            }
            SettingsSection("제목") {
                SettingsRow("보이는 것") {
                    Segments("보이는 것", selection: store.binding(\.appearance.showTitles), choices: [
                        Choice(.appNameAndWindowTitle, "앱과 창"), Choice(.windowTitle, "창 제목"), Choice(.appName, "앱 이름"),
                    ])
                    .fixedSize()
                }
                SettingsRow("길면 줄이는 곳") {
                    Segments("길면 줄이는 곳", selection: store.binding(\.appearance.titleTruncation), choices: [
                        Choice(.start, "앞"), Choice(.middle, "가운데"), Choice(.end, "뒤"),
                    ])
                    .fixedSize()
                }
                SettingsToggle("창 제목 가리기", hint: "화면을 함께 볼 때 앱 이름만 보여 줍니다.", isOn: store.binding(\.appearance.maskTitles))
                SettingsToggle("최소화와 전체 화면 표시", isOn: store.binding(\.appearance.showStatusIcons))
                SettingsToggle("Space 번호 표시", isOn: store.binding(\.appearance.showSpaceNumbers))
            }
            SettingsSection("움직임") {
                SettingsSlider(
                    "나타나기까지",
                    hint: "짧게 눌렀다 떼면 창을 띄우지 않고 바로 바꿉니다.",
                    value: Binding {
                        Double(store.settings.animation.summonDelayMs)
                    } set: { delay in
                        store.update { $0.animation.summonDelayMs = Int(delay) }
                    },
                    in: 0...500,
                    step: 10,
                    valueText: "\(store.settings.animation.summonDelayMs) ms"
                )
                SettingsToggle("부드럽게 스크롤", hint: "시스템의 동작 줄이기를 따릅니다.", isOn: store.binding(\.animation.enabled))
            }
        }
    }
}

private struct SwitcherInputTab: View {
    let store: PreferenceStore

    var body: some View {
        PageScroll {
            SettingsSection("키보드") {
                SettingsToggle("화살표 키로 이동", isOn: store.binding(\.input.arrowKeysEnabled))
                SettingsToggle("H J K L 로 이동", isOn: store.binding(\.input.vimKeysEnabled))
            }
            SettingsSection("마우스") {
                SettingsToggle("올려놓으면 고르기", isOn: store.binding(\.input.mouseHoverEnabled))
                SettingsToggle(
                    "여러 창 고르기",
                    hint: "끌거나 ⌘, ⇧ 를 누르고 클릭해 여러 개를 고른 뒤, 오른쪽 클릭 메뉴로 한꺼번에 닫거나 최소화합니다.",
                    isOn: store.binding(\.input.multiSelectEnabled)
                )
            }
            SettingsSection("창이 열려 있는 동안 쓰는 키") {
                key("W", "창 닫기")
                key("M", "최소화")
                key("F", "전체 화면")
                key("Q", "앱 종료")
                key("␣", "열어 두기")
            }
        }
    }

    private func key(_ key: String, _ title: LocalizedStringResource) -> some View {
        SettingsRow(title) { KeyCaps(text: key) }
    }
}

private struct SwitcherHiddenAppsTab: View {
    let store: PreferenceStore
    @State private var isChoosingApp = false

    var body: some View {
        PageScroll {
            SettingsSection("숨길 앱", count: store.settings.exceptions.count) {
                if store.settings.exceptions.isEmpty {
                    EmptyState(symbol: "eye.slash", "숨긴 앱이 없습니다.", detail: "창 전환에 나오지 않게 할 앱을 더하세요.")
                    Hairline()
                }
                ForEach(store.settings.exceptions) { rule in
                    SettingsRow(.verbatim(name(of: rule.bundleIDPrefix)), hint: .verbatim(rule.bundleIDPrefix)) {
                        IconButton("목록에서 빼기", symbol: "xmark") {
                            store.update { $0.exceptions.removeAll { $0.id == rule.id } }
                        }
                    }
                }
                SettingsRow("앱 더하기") {
                    HStack(spacing: Metric.gap) {
                        Menu {
                            ForEach(candidates, id: \.bundleIdentifier) { app in
                                Button { add(app.bundleIdentifier) } label: { Text(verbatim: app.displayName) }
                            }
                        } label: {
                            SelectFace(name: "앱 더하기", text: "실행 중인 앱")
                        }
                        .menuStyle(.button)
                        .menuIndicator(.hidden)
                        .buttonStyle(.box())
                        .fixedSize()
                        Button("다른 앱…") { isChoosingApp = true }.buttonStyle(.box())
                    }
                }
            }
        }
        .fileImporter(isPresented: $isChoosingApp, allowedContentTypes: [.application]) { result in
            if case .success(let url) = result, let identifier = Bundle(url: url)?.bundleIdentifier {
                add(identifier)
            }
        }
    }

    private var candidates: [ApplicationIdentity] {
        ApplicationIdentity.runningRegularApplications.filter { app in
            !store.settings.exceptions.contains { $0.bundleIDPrefix == app.bundleIdentifier }
        }
    }

    private func add(_ identifier: String) {
        guard !store.settings.exceptions.contains(where: { $0.bundleIDPrefix == identifier }) else {
            return
        }
        store.update { $0.exceptions.append(ExceptionRule(bundleIDPrefix: identifier, hide: .always)) }
    }

    private func name(of identifier: String) -> String {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: identifier)
            .map { $0.deletingPathExtension().lastPathComponent } ?? identifier
    }
}

private struct SwitcherAdvancedTab: View {
    let tool: SwitcherTool
    @State private var isConfirmingReset = false

    var body: some View {
        let store = tool.store
        PageScroll {
            SettingsSection("시스템과 함께 쓰기") {
                SettingsToggle(
                    "macOS 의 ⌘⇥ 끄기",
                    hint: "창 전환에 ⌘⇥ 를 쓸 때 켜세요. b-tool 을 종료하면 되돌립니다.",
                    isOn: Binding { store.settings.advanced.disableNativeCmdTab } set: { tool.setDisablesNativeCommandTab($0) }
                )
                SettingsRow("단축키가 듣지 않을 때") {
                    Button("키 입력 다시 연결", action: tool.restartEventTap).buttonStyle(.box()).disabled(!tool.isRunning)
                }
            }
            SettingsSection("비공개 API") {
                SettingsToggle(
                    "다른 Space 의 창도 보기",
                    isOn: store.binding(\.advanced.usePrivateSpaceAPIs)
                )
                SettingsToggle(
                    "고른 창만 앞으로",
                    hint: "끄면 같은 앱의 다른 창이 함께 나올 수 있습니다.",
                    isOn: store.binding(\.advanced.usePreciseFocus)
                )
                SettingsToggle("최소화한 창 미리보기", isOn: store.binding(\.advanced.captureMinimizedWindows))
            }
            SettingsSection("초기화") {
                SettingsRow("창 전환 설정을 기본값으로") {
                    Button("기본값 복원…") { isConfirmingReset = true }.buttonStyle(.box(.destructive))
                }
            }
        }
        .alert("창 전환 설정을 기본값으로 되돌릴까요?", isPresented: $isConfirmingReset) {
            Button("기본값 복원", role: .destructive) {
                store.reset()
                tool.setDisablesNativeCommandTab(false)
            }
            Button("취소", role: .cancel) {}
        } message: {
            Text("단축키와 숨길 앱 목록도 처음 상태로 돌아갑니다.")
        }
    }
}
