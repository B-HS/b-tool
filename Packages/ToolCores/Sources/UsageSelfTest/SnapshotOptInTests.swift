import AppKit
import ImageIO
import SwiftUI
import UsageCore
import UsagePanel

private final class SnapshotMetadataStore: AccountMetadataStoring, @unchecked Sendable {
  private let accounts: [ProviderAccount]

  init(_ accounts: [ProviderAccount]) {
    self.accounts = accounts
  }

  func loadAccounts() throws -> [ProviderAccount] {
    accounts
  }

  func saveAccounts(_ accounts: [ProviderAccount]) throws {}
}

private struct SnapshotProvider: UsageProvider {
  let descriptor: ProviderDescriptor

  func fetchUsage(
    for account: ProviderAccount,
    credentials: AccountCredentials,
    context: ProviderContext
  ) async throws -> UsageFetchResult {
    let now = context.currentDate()
    switch descriptor.id.rawValue {
    case "claude":
      return UsageFetchResult(
        metrics: [
          UsageMetric(id: "session", title: "세션 (5시간)", usedFraction: 0.42, resetsAt: now.addingTimeInterval(7200), window: 18000, isPrimary: true),
          UsageMetric(id: "weekly", title: "주간", usedFraction: 0.18, resetsAt: now.addingTimeInterval(3 * 86400), window: 604800),
        ],
        planName: "Max"
      )
    case "ollama-cloud":
      return UsageFetchResult(
        metrics: [
          UsageMetric(id: "monthly", title: "월간 포함 크레딧", usedFraction: 0.275, detail: "잔액 $72.50 / $100.00", isPrimary: true),
          UsageMetric(id: "purchased", title: "구매 크레딧", detail: "잔액 $25.00"),
        ]
      )
    case "codex":
      return UsageFetchResult(
        metrics: [
          UsageMetric(id: "window-18000", title: "세션 (5시간)", usedFraction: 0.15, resetsAt: now.addingTimeInterval(3 * 3600), window: 18000, isPrimary: true),
          UsageMetric(id: "window-604800", title: "주간", usedFraction: 0.05, resetsAt: now.addingTimeInterval(5 * 86400), window: 604800),
        ],
        planName: "Pro"
      )
    default:
      return UsageFetchResult(
        metrics: [
          UsageMetric(id: "rolling", title: "롤링 (5시간)", usedFraction: 0.30, resetsAt: now.addingTimeInterval(2 * 3600), window: 18000, isPrimary: true),
          UsageMetric(id: "weekly", title: "주간", usedFraction: 0.20, resetsAt: now.addingTimeInterval(4 * 86400), window: 604800),
          UsageMetric(id: "monthly", title: "월간", usedFraction: 0.10, resetsAt: now.addingTimeInterval(20 * 86400), window: 2592000),
        ],
        planName: "Go"
      )
    }
  }
}

private func snapshotDescriptor(_ id: ProviderID, _ name: String, _ icon: IconSource, _ hex: UInt32) -> ProviderDescriptor {
  ProviderDescriptor(
    id: id,
    displayName: name,
    summary: "",
    icon: icon,
    tint: RGBAColor(hex: hex),
    credentialFields: []
  )
}

@MainActor
private func writeSnapshot(_ view: some View, size: CGSize, scale: CGFloat, url: URL) throws {
  let renderer = ImageRenderer(content: view.frame(width: size.width, height: size.height))
  renderer.scale = scale
  guard let cgImage = renderer.cgImage else {
    throw ExpectationFailure(description: "ImageRenderer 결과가 없습니다: \(url.lastPathComponent)")
  }
  guard let destination = CGImageDestinationCreateWithURL(url as CFURL, "public.png" as CFString, 1, nil) else {
    throw ExpectationFailure(description: "PNG destination 실패")
  }
  CGImageDestinationAddImage(destination, cgImage, nil)
  guard CGImageDestinationFinalize(destination) else {
    throw ExpectationFailure(description: "PNG 저장 실패: \(url.lastPathComponent)")
  }
}

/// `USAGER_SNAPSHOT_DIR`가 있으면 패널 레이아웃을 PNG로 렌더해 시각 확인용으로 남긴다.
@MainActor
func runOptInSnapshotTests() async {
  guard let dirPath = ProcessInfo.processInfo.environment["USAGER_SNAPSHOT_DIR"], !dirPath.isEmpty else {
    return
  }
  suite("Snapshot (opt-in)")
  await testOnMain("컴팩트·일반·빈 상태 패널을 PNG로 렌더한다") {
    let dir = URL(fileURLWithPath: dirPath, isDirectory: true)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)

    let descriptors = [
      snapshotDescriptor("claude", "Claude", .symbol("asterisk"), 0xD97757),
      snapshotDescriptor("ollama-cloud", "Ollama Cloud", .symbol("cloud.fill"), 0x525C6B),
      snapshotDescriptor("codex", "ChatGPT (Codex)", .symbol("terminal.fill"), 0x10A37F),
      snapshotDescriptor("opencode-go", "OpenCode Go", .symbol("chevron.left.forwardslash.chevron.right"), 0x5A67D8),
    ]
    let accounts = [
      ProviderAccount(providerID: "claude", label: "개인 Claude", createdAt: Date(timeIntervalSince1970: 1)),
      ProviderAccount(providerID: "claude", label: "회사 Claude", createdAt: Date(timeIntervalSince1970: 2)),
      ProviderAccount(providerID: "ollama-cloud", label: "Ollama Cloud", createdAt: Date(timeIntervalSince1970: 3)),
      ProviderAccount(providerID: "codex", label: "Codex Pro", createdAt: Date(timeIntervalSince1970: 4)),
      ProviderAccount(providerID: "opencode-go", label: "OpenCode Go", createdAt: Date(timeIntervalSince1970: 5)),
    ]
    let catalog = ProviderCatalog(providers: descriptors.map { SnapshotProvider(descriptor: $0) })
    let repository = AccountRepository(
      metadataStore: SnapshotMetadataStore(accounts),
      credentialStore: InMemoryCredentialStore()
    )
    let suiteName = "usager-snapshot-\(UUID().uuidString)"
    let defaults = UserDefaults(suiteName: suiteName)!
    defaults.removePersistentDomain(forName: suiteName)
    defer {
      UserDefaults.standard.removePersistentDomain(forName: suiteName)
      let url = FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent("Library/Preferences/\(suiteName).plist")
      try? FileManager.default.removeItem(at: url)
    }

    let state = AppState(
      catalog: catalog,
      repository: repository,
      http: StubHTTPClient { _ in response(500) },
      defaults: defaults,
      refreshInterval: 3600
    )
    await state.refreshNow()

    let registry = PanelWidgetRegistry(widgets: [MoveHandleWidget(), AccountsPanelWidget(), ResizeHandleWidget()])
    let actions = PanelActions(
      selectAccount: { _ in },
      deselectAccount: {},
      refreshNow: {},
      openAccountManager: {},
      makeDetailView: { _ in AnyView(EmptyView()) }
    )
    let background = Color(red: 0.18, green: 0.21, blue: 0.27)
    @MainActor
    func panel(width: CGFloat, height: CGFloat) -> some View {
      ZStack {
        background
        DockPanelRootView(appState: state, widgetRegistry: registry, actions: actions)
          .frame(width: width, height: height)
      }
      .frame(width: width, height: height)
    }

    try writeSnapshot(panel(width: 784, height: 34.76), size: CGSize(width: 784, height: 35), scale: 3, url: dir.appendingPathComponent("panel-compact.png"))
    try writeSnapshot(panel(width: 784, height: 52), size: CGSize(width: 784, height: 52), scale: 2, url: dir.appendingPathComponent("panel-regular.png"))

    let emptyState = AppState(
      catalog: catalog,
      repository: AccountRepository(metadataStore: SnapshotMetadataStore([]), credentialStore: InMemoryCredentialStore()),
      http: StubHTTPClient { _ in response(500) },
      defaults: defaults,
      refreshInterval: 3600
    )
    let emptyView = ZStack {
      background
      DockPanelRootView(appState: emptyState, widgetRegistry: registry, actions: actions)
        .frame(width: 300, height: 34.76)
    }
    .frame(width: 300, height: 34.76)
    try writeSnapshot(emptyView, size: CGSize(width: 300, height: 35), scale: 3, url: dir.appendingPathComponent("panel-empty-state.png"))
  }
}
