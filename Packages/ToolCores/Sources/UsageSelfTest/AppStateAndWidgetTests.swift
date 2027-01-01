import Foundation
import SwiftUI
import UsageCore
import UsagePanel

private final class UIProviderStub: UsageProvider, AccountAutoImporting, @unchecked Sendable {
  let descriptor: ProviderDescriptor
  private let calls = LockedBox<[(AccountID, AccountCredentials)]>([])
  private let response: @Sendable (AccountID, AccountCredentials) throws -> UsageFetchResult
  private let delayNanoseconds: UInt64

  init(
    id: ProviderID = "fake",
    fields: [CredentialFieldSpec] = [
      CredentialFieldSpec(id: "apiKey", title: "API 키", kind: .secret),
      CredentialFieldSpec(id: "note", title: "메모", kind: .text, isRequired: false),
    ],
    delayNanoseconds: UInt64 = 0,
    response: @escaping @Sendable (AccountID, AccountCredentials) throws -> UsageFetchResult
  ) {
    self.delayNanoseconds = delayNanoseconds
    self.descriptor = ProviderDescriptor(
      id: id,
      displayName: "Fake",
      summary: "테스트용",
      icon: .monogram("F"),
      tint: RGBAColor(hex: 0x336699),
      credentialFields: fields
    )
    self.response = response
  }

  var callCount: Int {
    calls.get().count
  }

  var capturedCalls: [(AccountID, AccountCredentials)] {
    calls.get()
  }

  func fetchUsage(
    for account: ProviderAccount,
    credentials: AccountCredentials,
    context: ProviderContext
  ) async throws -> UsageFetchResult {
    calls.update { $0.append((account.id, credentials)) }
    if delayNanoseconds > 0 {
      try await Task.sleep(nanoseconds: delayNanoseconds)
    }
    return try response(account.id, credentials)
  }

  var autoImportSources: [AutoImportSource] {
    [AutoImportSource(id: "stub", title: "스텁 가져오기", detail: "테스트")]
  }

  func importAccount(from sourceID: String, context: ProviderContext) async throws -> ImportedAccount {
    ImportedAccount(
      suggestedLabel: "가져온 계정",
      options: ["note": "imported"],
      credentials: AccountCredentials(["apiKey": "imported-key"])
    )
  }
}

private final class MultiImportProviderStub: UsageProvider, AccountAutoImporting, @unchecked Sendable {
  let descriptor: ProviderDescriptor
  private let receivedExisting = LockedBox<[ProviderAccount]>([])

  init(id: ProviderID) {
    self.descriptor = ProviderDescriptor(
      id: id,
      displayName: "Multi",
      summary: "다중 가져오기 테스트용",
      icon: .monogram("M"),
      tint: RGBAColor(hex: 0x222222),
      credentialFields: [
        CredentialFieldSpec(id: "configDir", title: "설정 디렉터리", kind: .filePath, isRequired: false),
      ]
    )
  }

  var existingAccountIDsPassed: [AccountID] {
    receivedExisting.get().map(\.id)
  }

  func fetchUsage(
    for account: ProviderAccount,
    credentials: AccountCredentials,
    context: ProviderContext
  ) async throws -> UsageFetchResult {
    UsageFetchResult(metrics: [])
  }

  var autoImportSources: [AutoImportSource] {
    [AutoImportSource(id: "stub", title: "프로필 가져오기")]
  }

  func importAccount(from sourceID: String, context: ProviderContext) async throws -> ImportedAccount {
    ImportedAccount(suggestedLabel: "Multi (a)", options: ["configDir": "/tmp/a"])
  }

  func importAccounts(
    from sourceID: String,
    context: ProviderContext,
    existingAccounts: [ProviderAccount]
  ) async throws -> [ImportedAccount] {
    receivedExisting.set(existingAccounts)
    return [
      ImportedAccount(suggestedLabel: "Multi (a)", options: ["configDir": "/tmp/a"]),
      ImportedAccount(suggestedLabel: "Multi (b)", options: ["configDir": "/tmp/b"]),
    ]
  }
}

private final class FailingMetadataStore: AccountMetadataStoring, @unchecked Sendable {
  private let lock = NSLock()
  private var attempted: [ProviderAccount] = []

  var lastAttemptedAccounts: [ProviderAccount] {
    lock.lock()
    defer { lock.unlock() }
    return attempted
  }

  func loadAccounts() throws -> [ProviderAccount] {
    []
  }

  func saveAccounts(_ accounts: [ProviderAccount]) throws {
    lock.lock()
    attempted = accounts
    lock.unlock()
    throw UsageProviderError.configuration("저장 실패")
  }
}

@MainActor private var trackedDefaultsSuites: [String] = []

@MainActor
private func trackDefaultsSuite(_ name: String) -> UserDefaults {
  trackedDefaultsSuites.append(name)
  let defaults = UserDefaults(suiteName: name)!
  defaults.removePersistentDomain(forName: name)
  return defaults
}

@MainActor
private func cleanupTrackedDefaultsSuites() {
  for name in trackedDefaultsSuites {
    UserDefaults.standard.removePersistentDomain(forName: name)
    let url = FileManager.default.homeDirectoryForCurrentUser
      .appendingPathComponent("Library/Preferences/\(name).plist")
    try? FileManager.default.removeItem(at: url)
  }
  trackedDefaultsSuites.removeAll()
}

@MainActor
private func waitUntil(timeout: TimeInterval = 2.0, _ condition: @MainActor () async -> Bool) async -> Bool {
  let deadline = Date().addingTimeInterval(timeout)
  while Date() < deadline {
    if await condition() { return true }
    try? await Task.sleep(nanoseconds: 20_000_000)
  }
  return await condition()
}

private struct Fixture {
  let state: AppState
  let provider: UIProviderStub
  let repository: AccountRepository
  let credentialsStore: InMemoryCredentialStore
  let defaults: UserDefaults
  let metadataURL: URL
}

@MainActor
private func makeFixture(refreshInterval: TimeInterval = 0.08) -> Fixture {
  let root = temporaryDirectory("appstate")
  let metadataURL = root.appendingPathComponent("accounts.json")
  let metadataStore = JSONAccountMetadataStore(fileURL: metadataURL)
  let credentialsStore = InMemoryCredentialStore()
  let repository = AccountRepository(metadataStore: metadataStore, credentialStore: credentialsStore)
  let provider = UIProviderStub { accountID, credentials in
    UsageFetchResult(
      metrics: [
        UsageMetric(
          id: "session",
          title: "세션",
          usedFraction: credentials["apiKey"] == "key-2" ? 0.7 : 0.4,
          isPrimary: true
        ),
      ],
      planName: "Test"
    )
  }
  let catalog = ProviderCatalog(providers: [provider])
  let suiteName = "usager-selftest-\(UUID().uuidString)"
  let defaults = trackDefaultsSuite(suiteName)
  let http = StubHTTPClient { _ in response(500) }
  let state = AppState(
    catalog: catalog,
    repository: repository,
    http: http,
    defaults: defaults,
    refreshInterval: refreshInterval,
    loadPersistedAccounts: false
  )
  return Fixture(
    state: state,
    provider: provider,
    repository: repository,
    credentialsStore: credentialsStore,
    defaults: defaults,
    metadataURL: metadataURL
  )
}

@MainActor
func runAppStateAndWidgetTests() async {
  suite("WidgetContext 구성")
  await testOnMain("WidgetContext는 모델과 액션을 값으로 전달한다") {
    let model = PanelModel(cards: [], totalAccountCount: 0, isRefreshing: false, lastRefreshAt: nil, nextRefreshAt: nil)
    let actions = PanelActions(
      selectAccount: { _ in },
      deselectAccount: {},
      refreshNow: {},
      openAccountManager: {},
      makeDetailView: { _ in AnyView(EmptyView()) }
    )
    let context = WidgetContext(
      model: model,
      actions: actions,
      theme: .dock,
      icons: .shared,
      selectedAccountID: nil,
      now: Date(timeIntervalSince1970: 0)
    )
    try expectEqual(context.model.totalAccountCount, 0)
    try expect(context.selectedAccountID == nil)
  }

  await testOnMain("보조 지표는 사용률이 있는 지표를 우선 선택한다") {
    let t0 = Date(timeIntervalSince1970: 0)
    let account = ProviderAccount(providerID: "ollama-cloud", label: "Ollama")
    let snapshot = UsageSnapshot(accountID: account.id, providerID: account.providerID, fetchedAt: t0, metrics: [
      UsageMetric(id: "monthly", title: "월간", usedFraction: 0.275, isPrimary: true),
      UsageMetric(id: "purchased", title: "구매 크레딧", detail: "잔액 $25.00"),
      UsageMetric(id: "weekly", title: "주간", usedFraction: 0.4),
    ])
    let usage = AccountUsage(accountID: account.id, providerID: account.providerID, snapshot: snapshot)
    let card = AccountCardModel(account: account, provider: nil, usage: usage, isLoading: false)
    try expectEqual(card.secondaryMetric?.id, "weekly")

    let onlyDetailSnapshot = UsageSnapshot(accountID: account.id, providerID: account.providerID, fetchedAt: t0, metrics: [
      UsageMetric(id: "monthly", title: "월간", usedFraction: 0.5, isPrimary: true),
      UsageMetric(id: "purchased", title: "구매 크레딧", detail: "잔액 $25.00"),
    ])
    let onlyDetailUsage = AccountUsage(accountID: account.id, providerID: account.providerID, snapshot: onlyDetailSnapshot)
    let onlyDetailCard = AccountCardModel(account: account, provider: nil, usage: onlyDetailUsage, isLoading: false)
    try expect(onlyDetailCard.secondaryMetric == nil)
  }

  suite("PanelModelBuilder와 PanelSizing")
  await testOnMain("Provider 순서와 생성 시각으로 정렬하고 비활성 계정은 패널에서 뺀다") {
    let descriptors = [
      ProviderDescriptor(id: "p1", displayName: "P1", summary: "", icon: .monogram("1"), tint: RGBAColor(hex: 0x111111), credentialFields: []),
      ProviderDescriptor(id: "p2", displayName: "P2", summary: "", icon: .monogram("2"), tint: RGBAColor(hex: 0x222222), credentialFields: []),
    ]
    let t0 = Date(timeIntervalSince1970: 1000)
    let a = ProviderAccount(providerID: "p2", label: "P2 계정", createdAt: t0)
    let b = ProviderAccount(providerID: "p1", label: "P1 나중", createdAt: t0.addingTimeInterval(2))
    let c = ProviderAccount(providerID: "p1", label: "P1 먼저", createdAt: t0.addingTimeInterval(1))
    let disabled = ProviderAccount(providerID: "p1", label: "숨김", isEnabled: false, createdAt: t0)
    let usage = AccountUsage(
      accountID: c.id,
      providerID: "p1",
      snapshot: UsageSnapshot(
        accountID: c.id,
        providerID: "p1",
        fetchedAt: t0,
        planName: "Pro",
        metrics: [UsageMetric(id: "session", title: "세션", usedFraction: 0.5, isPrimary: true)]
      ),
      failure: nil,
      isLoading: false
    )
    let model = PanelModelBuilder.build(
      accounts: [a, b, c, disabled],
      descriptors: descriptors,
      usages: [c.id: usage],
      isRefreshing: false,
      lastRefreshAt: nil,
      nextRefreshAt: nil
    )
    try expectEqual(model.totalAccountCount, 4)
    try expectEqual(model.cards.map(\.account.label), ["P1 먼저", "P1 나중", "P2 계정"])
    try expectEqual(model.cards[0].providerName, "P1")
    try expectEqual(model.cards[0].primaryMetric?.usedFraction, 0.5)
    try expectEqual(model.cards[0].id, c.id)
    try expectEqual(model.cards[1].isLoading, false)
    try expectEqual(model.cards[1].shortMessage, "대기 중")
  }

  await testOnMain("PanelSizing 폭 계산") {
    try expectEqual(PanelSizing.desiredWidth(cardCount: 0), 262)
    try expectEqual(PanelSizing.desiredWidth(cardCount: 0, trailingWidgetCount: 0), 212)
    try expectEqual(PanelSizing.desiredWidth(cardCount: 0, leadingWidgetCount: 1, trailingWidgetCount: 2), 12 + 200 + 36 + 88 + 18)
    try expectEqual(PanelSizing.desiredWidth(cardCount: 1), 194)
    try expectEqual(PanelSizing.desiredWidth(cardCount: 1, leadingWidgetCount: 2, trailingWidgetCount: 2), 12 + 132 + 72 + 88 + 24)
    let two = PanelSizing.desiredWidth(cardCount: 2)
    let four = PanelSizing.desiredWidth(cardCount: 4)
    try expect(four > two && two > 194)
    try expectEqual(PanelSizing.desiredWidth(cardCount: 2, leadingWidths: [], trailingWidths: [44, 12]), 350)
    try expectEqual(PanelSizing.desiredWidth(cardCount: 0, leadingWidths: [], trailingWidths: [44, 12]), 280)
    try expectEqual(ResizeHandleWidget().fixedWidth, 8)
    try expectEqual(MoveHandleWidget().slot, .leading)
    try expectEqual(MoveHandleWidget().fixedWidth, 10)
  }

  suite("PanelWidgetRegistry")
  await testOnMain("슬롯과 priority로 정렬하고 같은 id 등록은 순서를 유지한 채 교체한다") {
    final class Widget: PanelWidget {
      let id: String
      let slot: PanelSlot
      let priority: Int
      let tag: String
      init(id: String, slot: PanelSlot = .main, priority: Int = 0, tag: String = "") {
        self.id = id
        self.slot = slot
        self.priority = priority
        self.tag = tag
      }
      func makeView(context: WidgetContext) -> AnyView {
        AnyView(Text(tag))
      }
    }
    let registry = PanelWidgetRegistry(widgets: [
      Widget(id: "b", slot: .main, priority: 5, tag: "b1"),
      Widget(id: "a", slot: .main, priority: 0, tag: "a"),
      Widget(id: "trail", slot: .trailing, priority: 0),
      Widget(id: "lead", slot: .leading, priority: 0),
      Widget(id: "c", slot: .main, priority: 5, tag: "c"),
    ])
    try expectEqual(registry.widgets(in: .main).map(\.id), ["a", "b", "c"])
    try expectEqual(registry.widgets(in: .trailing).map(\.id), ["trail"])
    try expectEqual(registry.widgets(in: .leading).map(\.id), ["lead"])
    registry.register(Widget(id: "b", slot: .main, priority: 1, tag: "b2"))
    try expectEqual(registry.widgets(in: .main).map(\.id), ["a", "b", "c"])
    registry.register(Widget(id: "c", slot: .main, priority: 0, tag: "c2"))
    try expectEqual(registry.widgets(in: .main).map(\.id), ["a", "c", "b"])
    try expect(registry.widget(id: "b") != nil)
    try expect(registry.widget(id: "missing") == nil)
  }

  suite("DetailSectionRegistry")
  await testOnMain("상세 섹션을 priority와 등록 순서로 정렬한다") {
    final class Section: AccountDetailSection {
      let id: String
      let priority: Int
      init(id: String, priority: Int = 0) {
        self.id = id
        self.priority = priority
      }
      func makeView(context: DetailSectionContext) -> AnyView {
        AnyView(EmptyView())
      }
    }
    let registry = DetailSectionRegistry(sections: [
      Section(id: "b", priority: 2),
      Section(id: "a", priority: 0),
      Section(id: "c", priority: 2),
    ])
    try expectEqual(registry.sections.map(\.id), ["a", "b", "c"])
    registry.register(Section(id: "b", priority: 0))
    try expectEqual(registry.sections.map(\.id), ["b", "a", "c"])
  }

  suite("IconRendererRegistry")
  await testOnMain("기본 렌더러가 세 가지 IconSource를 처리한다") {
    let registry = IconRendererRegistry.shared
    try expect(registry.renderer(for: .symbol("cloud.fill"))?.id == "symbol")
    try expect(registry.renderer(for: .asset("Logo"))?.id == "asset")
    try expect(registry.renderer(for: .monogram("A"))?.id == "monogram")
  }

  await testOnMain("같은 id 렌더러를 교체 등록한다") {
    struct CustomRenderer: IconRenderer {
      let id = "symbol"
      func canRender(_ source: IconSource) -> Bool {
        if case .symbol = source { return true }
        return false
      }
      func render(_ source: IconSource, size: CGFloat, tint: Color) -> AnyView {
        AnyView(Text("custom"))
      }
    }
    let registry = IconRendererRegistry(renderers: [SymbolIconRenderer()])
    registry.register(CustomRenderer())
    let view = registry.renderer(for: .symbol("x"))?.render(.symbol("x"), size: 10, tint: .red)
    try expect(view != nil)
    let empty = IconRendererRegistry()
    try expect(empty.renderer(for: .symbol("x")) == nil)
  }

  suite("AppState")
  await testOnMain("계정 추가는 검증·저장 후 자동 조회한다") {
    let fixture = makeFixture()
    let state = fixture.state

    do {
      try state.addAccount(providerID: "fake", label: "", options: ["unknown": "ignored"], credentials: AccountCredentials())
      throw ExpectationFailure(description: "필수 자격 증명 없이 추가되면 안 됩니다")
    } catch let error as UsageProviderError {
      guard case .configuration(let message) = error else {
        throw ExpectationFailure(description: "configuration 오류가 아닙니다: \(error)")
      }
      try expect(message.contains("API 키"))
    }

    let account = try state.addAccount(
      providerID: "fake",
      label: "  개인 계정  ",
      options: ["unknown": "ignored", "note": "  메모  "],
      credentials: AccountCredentials(["apiKey": " key-1 ", "extra": "ignored"])
    )
    try expectEqual(account.label, "개인 계정")
    try expectEqual(account.options["note"], "메모")
    try expect(account.options["unknown"] == nil)
    let storedAccounts = try fixture.repository.loadAccounts()
    try expectEqual(storedAccounts.count, 1)
    let storedCredentials = try fixture.repository.credentials(for: account.id)
    try expectEqual(storedCredentials["apiKey"], "key-1")
    try expect(storedCredentials["extra"] == nil)

    let refreshed = await waitUntil { state.usages[account.id]?.snapshot != nil }
    try expect(refreshed, "자동 조회가 끝나야 합니다")
    try expectEqual(state.usages[account.id]?.snapshot?.metrics.first?.usedFraction, 0.4)
    try expectEqual(state.panelModel.cards.count, 1)
    try expectEqual(state.panelModel.cards.first?.account.label, "개인 계정")
    try expect(fixture.provider.callCount >= 1)
    try expectEqual(fixture.provider.capturedCalls.first?.1["apiKey"], "key-1")
  }

  await testOnMain("계정 수정은 자격 증명을 바꾸고 새 값으로 다시 조회한다") {
    let fixture = makeFixture()
    let state = fixture.state
    let account = try state.addAccount(
      providerID: "fake",
      label: "처음",
      options: [:],
      credentials: AccountCredentials(["apiKey": "key-1"])
    )
    let firstLoad = await waitUntil { state.usages[account.id]?.snapshot != nil }
    try expect(firstLoad)
    try expectEqual(state.usages[account.id]?.snapshot?.metrics.first?.usedFraction, 0.4)

    try state.updateAccount(
      account,
      label: "바뀜",
      options: ["note": "memo"],
      credentials: AccountCredentials(["apiKey": "key-2"])
    )
    try expectEqual(try fixture.repository.loadAccounts().first?.label, "바뀜")
    try expectEqual(try fixture.repository.credentials(for: account.id)["apiKey"], "key-2")
    let updated = await waitUntil { state.usages[account.id]?.snapshot?.metrics.first?.usedFraction == 0.7 }
    try expect(updated, "수정 후 새 자격 증명으로 조회되어야 합니다")
    try expectEqual(state.usages[account.id]?.snapshot?.metrics.first?.usedFraction, 0.7)
    try expectEqual(state.panelModel.cards.first?.account.label, "바뀜")
  }

  await testOnMain("비활성화·재활성화·삭제") {
    let fixture = makeFixture()
    let state = fixture.state
    let account = try state.addAccount(
      providerID: "fake",
      label: "계정",
      options: [:],
      credentials: AccountCredentials(["apiKey": "key-1"])
    )
    let loaded = await waitUntil { state.usages[account.id] != nil }
    try expect(loaded)

    state.selectedAccountID = account.id
    state.setAccountEnabled(account, isEnabled: false)
    try expect(state.selectedAccountID == nil)
    try expectEqual(state.panelModel.cards.count, 0)
    try expectEqual(state.panelModel.totalAccountCount, 1)
    try expectEqual(try fixture.repository.loadAccounts().first?.isEnabled, false)

    let disabledAccount = try fixture.repository.loadAccounts()[0]
    state.setAccountEnabled(disabledAccount, isEnabled: true)
    try expectEqual(state.panelModel.cards.count, 1)

    state.deleteAccount(disabledAccount)
    try expect(state.accounts.isEmpty)
    try expect(state.usages[account.id] == nil)
    let accountsAfterDelete = try fixture.repository.loadAccounts()
    try expect(accountsAfterDelete.isEmpty)
    let credentialsAfterDelete = try fixture.repository.credentials(for: account.id)
    try expect(credentialsAfterDelete.isEmpty)
  }

  await testOnMain("갱신 도중 삭제한 계정 결과는 다시 들어오지 않는다") {
    let root = temporaryDirectory("appstate-race")
    let repository = AccountRepository(
      metadataStore: JSONAccountMetadataStore(fileURL: root.appendingPathComponent("accounts.json")),
      credentialStore: InMemoryCredentialStore()
    )
    let provider = UIProviderStub(delayNanoseconds: 150_000_000) { _, _ in
      UsageFetchResult(metrics: [UsageMetric(id: "session", title: "세션", usedFraction: 0.3, isPrimary: true)])
    }
    let suiteName = "usager-selftest-\(UUID().uuidString)"
    let defaults = trackDefaultsSuite(suiteName)
    let state = AppState(
      catalog: ProviderCatalog(providers: [provider]),
      repository: repository,
      http: StubHTTPClient { _ in response(500) },
      defaults: defaults,
      refreshInterval: 60,
      loadPersistedAccounts: false
    )
    let account = try state.addAccount(
      providerID: "fake",
      label: "삭제 대상",
      options: [:],
      credentials: AccountCredentials(["apiKey": "key-1"])
    )
    let started = await waitUntil { state.isRefreshing }
    try expect(started, "자동 조회가 시작되어야 합니다")
    state.deleteAccount(account)
    let finished = await waitUntil { !state.isRefreshing }
    try expect(finished, "조회가 끝나야 합니다")
    try expect(state.usages[account.id] == nil)
    try expect(state.accounts.isEmpty)
    try expectEqual(state.panelModel.cards.count, 0)
  }

  await testOnMain("연결 테스트는 미리보기만 하고 저장하지 않는다") {
    let fixture = makeFixture()
    let state = fixture.state
    let account = ProviderAccount(providerID: "fake", label: "테스트")
    let preview = await state.testConnection(account: account, credentials: AccountCredentials(["apiKey": "candidate"]))
    try expectEqual(preview.usage.snapshot?.metrics.first?.usedFraction, 0.4)
    try expect(preview.updatedCredentials == nil)
    try expect(state.usages.isEmpty)
    let accountsBeforeSave = try fixture.repository.loadAccounts()
    try expect(accountsBeforeSave.isEmpty)
    try expectEqual(fixture.provider.capturedCalls.last?.1["apiKey"], "candidate")
  }

  await testOnMain("자동 가져오기") {
    let fixture = makeFixture()
    let imported = try await fixture.state.importAccount(providerID: "fake", sourceID: "stub")
    try expectEqual(imported.suggestedLabel, "가져온 계정")
    try expectEqual(imported.credentials["apiKey"], "imported-key")
    try expectEqual(fixture.state.autoImportSources(for: "fake").map(\.id), ["stub"])
  }

  await testOnMain("importAccounts 기본 구현은 단일 결과를 배열로 감싸고 여러 계정을 한 번에 저장한다") {
    let fixture = makeFixture()
    let state = fixture.state
    let single = try await state.importAccounts(providerID: "fake", sourceID: "stub")
    try expectEqual(single.map(\.suggestedLabel), ["가져온 계정"])

    let added = try state.addImportedAccounts(providerID: "fake", imported: [
      ImportedAccount(
        suggestedLabel: "가져온 A",
        options: ["note": "  메모 A  ", "unknown": "ignored"],
        credentials: AccountCredentials(["apiKey": "key-a"])
      ),
      ImportedAccount(
        suggestedLabel: "",
        options: [:],
        credentials: AccountCredentials(["apiKey": "key-b"])
      ),
    ])
    try expectEqual(added.count, 2)
    try expectEqual(added[0].label, "가져온 A")
    try expectEqual(added[0].options["note"], "메모 A")
    try expect(added[0].options["unknown"] == nil)
    try expectEqual(added[1].label, "Fake")
    try expectEqual(state.accounts.map(\.id), added.map(\.id))
    try expectEqual(try fixture.repository.loadAccounts().map(\.id), added.map(\.id))
    try expectEqual(try fixture.repository.credentials(for: added[0].id)["apiKey"], "key-a")
    try expectEqual(try fixture.repository.credentials(for: added[1].id)["apiKey"], "key-b")
    let refreshed = await waitUntil { state.usages[added[1].id]?.snapshot != nil }
    try expect(refreshed, "가져온 계정도 자동 조회되어야 합니다")
  }

  await testOnMain("여러 계정 가져오기는 하나라도 검증에 실패하면 아무것도 저장하지 않는다") {
    let fixture = makeFixture()
    let state = fixture.state
    do {
      _ = try state.addImportedAccounts(providerID: "fake", imported: [
        ImportedAccount(suggestedLabel: "정상", credentials: AccountCredentials(["apiKey": "key-a"])),
        ImportedAccount(suggestedLabel: "키 없음", credentials: AccountCredentials()),
      ])
      throw ExpectationFailure(description: "검증 오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .configuration(let message) = error else {
        throw ExpectationFailure(description: "configuration 오류가 아닙니다: \(error)")
      }
      try expect(message.contains("API 키"))
    }
    try expect(state.accounts.isEmpty)
    let storedAccounts = try fixture.repository.loadAccounts()
    try expect(storedAccounts.isEmpty)
  }

  await testOnMain("여러 계정 메타데이터 저장이 실패하면 먼저 저장한 자격 증명을 롤백한다") {
    let credentialsStore = InMemoryCredentialStore()
    let metadataStore = FailingMetadataStore()
    let repository = AccountRepository(metadataStore: metadataStore, credentialStore: credentialsStore)
    let provider = UIProviderStub { _, _ in UsageFetchResult(metrics: []) }
    let defaults = trackDefaultsSuite("usager-selftest-\(UUID().uuidString)")
    let state = AppState(
      catalog: ProviderCatalog(providers: [provider]),
      repository: repository,
      http: StubHTTPClient { _ in response(500) },
      defaults: defaults,
      refreshInterval: 60,
      loadPersistedAccounts: false
    )
    do {
      _ = try state.addImportedAccounts(providerID: "fake", imported: [
        ImportedAccount(suggestedLabel: "A", credentials: AccountCredentials(["apiKey": "key-a"])),
        ImportedAccount(suggestedLabel: "B", credentials: AccountCredentials(["apiKey": "key-b"])),
      ])
      throw ExpectationFailure(description: "저장 실패 오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .configuration = error else {
        throw ExpectationFailure(description: "configuration 오류가 아닙니다: \(error)")
      }
    }
    try expect(state.accounts.isEmpty)
    let attempted = metadataStore.lastAttemptedAccounts
    try expectEqual(attempted.count, 2)
    for account in attempted {
      let storedCredentials = try credentialsStore.loadCredentials(for: account.id)
      try expect(storedCredentials.isEmpty, "롤백되어야 합니다")
    }
  }

  await testOnMain("importAccounts는 provider의 다중 프로필 결과를 반환하고 같은 provider의 기존 계정만 전달한다") {
    let root = temporaryDirectory("appstate-multi-import")
    let repository = AccountRepository(
      metadataStore: JSONAccountMetadataStore(fileURL: root.appendingPathComponent("accounts.json")),
      credentialStore: InMemoryCredentialStore()
    )
    let provider = MultiImportProviderStub(id: "multi")
    let defaults = trackDefaultsSuite("usager-selftest-\(UUID().uuidString)")
    let state = AppState(
      catalog: ProviderCatalog(providers: [provider]),
      repository: repository,
      http: StubHTTPClient { _ in response(500) },
      defaults: defaults,
      refreshInterval: 60,
      loadPersistedAccounts: false
    )
    let existing = try state.addAccount(
      providerID: "multi",
      label: "기존",
      options: ["configDir": "/tmp/a"],
      credentials: AccountCredentials()
    )
    let imported = try await state.importAccounts(providerID: "multi", sourceID: "stub")
    try expectEqual(imported.map(\.suggestedLabel), ["Multi (a)", "Multi (b)"])
    try expectEqual(provider.existingAccountIDsPassed, [existing.id])
    let added = try state.addImportedAccounts(
      providerID: "multi",
      imported: imported.filter { $0.options["configDir"] != "/tmp/a" }
    )
    try expectEqual(added.count, 1)
    try expectEqual(added.first?.options["configDir"], "/tmp/b")
    try expectEqual(state.accounts.map(\.label), ["기존", "Multi (b)"])
  }

  await testOnMain("60초 기본 주기 상수와 타이머 반복·정지") {
    try expectEqual(AppState.defaultRefreshInterval, 60)
    let fixture = makeFixture(refreshInterval: 0.08)
    let state = fixture.state
    _ = try state.addAccount(
      providerID: "fake",
      label: "계정",
      options: [:],
      credentials: AccountCredentials(["apiKey": "key-1"])
    )
    state.start()
    let repeated = await waitUntil(timeout: 2.0) {
      fixture.provider.callCount >= 3
    }
    try expect(repeated, "타이머로 여러 번 조회되어야 합니다: \(fixture.provider.callCount)")
    try expect(state.nextRefreshAt != nil)
    state.stop()
    let isSettled = await waitUntil(timeout: 2.0) { !state.isRefreshing }
    try expect(isSettled, "멈출 때 진행 중이던 조회가 끝나야 합니다")
    let countAfterStop = fixture.provider.callCount
    try await Task.sleep(nanoseconds: 200_000_000)
    try expectEqual(fixture.provider.callCount, countAfterStop)
  }

  await testOnMain("패널 높이 직접 지정은 범위를 제한하고 UserDefaults에 저장한다") {
    let fixture = makeFixture()
    let state = fixture.state
    try expect(state.panelHeightOverride == nil)
    state.setPanelHeightOverride(64)
    try expectEqual(state.panelHeightOverride, 64)
    state.setPanelHeightOverride(10)
    try expectEqual(state.panelHeightOverride, 24)
    state.setPanelHeightOverride(500)
    try expectEqual(state.panelHeightOverride, 200)
    state.setPanelHeightOverride(48.5)

    let reloaded = AppState(
      catalog: ProviderCatalog(providers: []),
      repository: fixture.repository,
      http: StubHTTPClient { _ in response(500) },
      defaults: fixture.defaults,
      loadPersistedAccounts: false
    )
    try expectEqual(reloaded.panelHeightOverride, 48.5)
    reloaded.setPanelHeightOverride(nil)
    try expect(reloaded.panelHeightOverride == nil)
    let reloadedAgain = AppState(
      catalog: ProviderCatalog(providers: []),
      repository: fixture.repository,
      http: StubHTTPClient { _ in response(500) },
      defaults: fixture.defaults,
      loadPersistedAccounts: false
    )
    try expect(reloadedAgain.panelHeightOverride == nil)
  }

  await testOnMain("높이 동기화 모드와 좌우 위치 오프셋을 저장한다") {
    let fixture = makeFixture()
    let state = fixture.state
    state.setDockPanelHeight(40)
    try expectEqual(state.dockPanelHeight, 40)
    try expect(state.isHeightSynced)
    state.setHeightSynced(false)
    try expectEqual(state.panelHeightOverride, 40)
    try expect(!state.isHeightSynced)
    state.setHeightSynced(true)
    try expect(state.isHeightSynced)
    try expect(state.panelHeightOverride == nil)

    state.setPanelHorizontalOffset(123.5)
    try expectEqual(state.panelHorizontalOffset, 123.5)
    state.setPanelHorizontalOffset(-99999)
    try expectEqual(state.panelHorizontalOffset, -4000)
    state.setPanelHorizontalOffset(250)

    let reloaded = AppState(
      catalog: ProviderCatalog(providers: []),
      repository: fixture.repository,
      http: StubHTTPClient { _ in response(500) },
      defaults: fixture.defaults,
      loadPersistedAccounts: false
    )
    try expectEqual(reloaded.panelHorizontalOffset, 250)
    reloaded.setPanelHorizontalOffset(0)
    try expectEqual(reloaded.panelHorizontalOffset, 0)
  }

  await testOnMain("패널 설정을 UserDefaults에 저장하고 다시 읽는다") {
    let fixture = makeFixture()
    fixture.state.panelSide = .left
    fixture.state.isPanelVisible = false
    let reloaded = AppState(
      catalog: ProviderCatalog(providers: []),
      repository: fixture.repository,
      http: StubHTTPClient { _ in response(500) },
      defaults: fixture.defaults,
      loadPersistedAccounts: false
    )
    try expectEqual(reloaded.panelSide, .left)
    try expectEqual(reloaded.isPanelVisible, false)
  }

  await testOnMain("편의 기능 설정을 저장하고 범위를 제한한다") {
    let fixture = makeFixture()
    let state = fixture.state
    try expectEqual(state.panelOpacity, 1.0)
    try expect(state.isPanelOnScreen == false)

    state.setPanelOpacity(0.72)
    try expectEqual(state.panelOpacity, 0.72)
    state.setPanelOpacity(5)
    try expectEqual(state.panelOpacity, 1.0)
    state.setPanelOpacity(0.1)
    try expectEqual(state.panelOpacity, 0.4)
    state.setPanelOpacity(0.72)

    state.setPanelOnScreen(true)
    try expect(state.isPanelOnScreen)
    state.setPanelOnScreen(false)
    try expect(!state.isPanelOnScreen)

    state.setRefreshInterval(300)
    try expectEqual(state.refreshInterval, 300)
    state.setRefreshInterval(1)
    try expectEqual(state.refreshInterval, 15)
    state.setRefreshInterval(300)

    let reloaded = AppState(
      catalog: ProviderCatalog(providers: []),
      repository: fixture.repository,
      http: StubHTTPClient { _ in response(500) },
      defaults: fixture.defaults,
      loadPersistedAccounts: false
    )
    try expectEqual(reloaded.panelOpacity, 0.72)
    try expectEqual(reloaded.refreshInterval, 300)
  }

  await testOnMain("loadAccounts가 저장된 계정을 읽는다") {
    let fixture = makeFixture()
    let account = try fixture.state.addAccount(
      providerID: "fake",
      label: "저장됨",
      options: [:],
      credentials: AccountCredentials(["apiKey": "key-1"])
    )
    let reloaded = AppState(
      catalog: ProviderCatalog(providers: [fixture.provider]),
      repository: fixture.repository,
      http: StubHTTPClient { _ in response(500) },
      defaults: fixture.defaults
    )
    try expectEqual(reloaded.accounts.map(\.id), [account.id])
    try expectEqual(reloaded.providerDescriptors.map(\.id), ["fake"])
  }

  cleanupTrackedDefaultsSuites()
}

