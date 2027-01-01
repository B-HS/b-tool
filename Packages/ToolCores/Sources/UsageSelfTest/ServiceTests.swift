import Foundation
import UsageCore
import UsageProviders

private final class FakeProvider: UsageProvider, AccountAutoImporting, @unchecked Sendable {
  let descriptor: ProviderDescriptor
  private let behavior: @Sendable (ProviderAccount, AccountCredentials, ProviderContext) async throws -> UsageFetchResult
  private let lock = NSLock()
  private var captured: [(AccountID, AccountCredentials)] = []

  init(
    id: ProviderID = "fake",
    credentialFields: [CredentialFieldSpec] = [],
    behavior: @escaping @Sendable (ProviderAccount, AccountCredentials, ProviderContext) async throws -> UsageFetchResult
  ) {
    self.descriptor = ProviderDescriptor(
      id: id,
      displayName: "Fake",
      summary: "",
      icon: .monogram("F"),
      tint: RGBAColor(hex: 0x000000),
      credentialFields: credentialFields
    )
    self.behavior = behavior
  }

  var calls: [(id: AccountID, credentials: AccountCredentials)] {
    lock.lock()
    defer { lock.unlock() }
    return captured.map { ($0.0, $0.1) }
  }

  func fetchUsage(
    for account: ProviderAccount,
    credentials: AccountCredentials,
    context: ProviderContext
  ) async throws -> UsageFetchResult {
    lock.withLock {
      captured.append((account.id, credentials))
    }
    return try await behavior(account, credentials, context)
  }

  var autoImportSources: [AutoImportSource] { [] }

  func importAccount(from sourceID: String, context: ProviderContext) async throws -> ImportedAccount {
    throw UsageProviderError.unsupported("fake importer")
  }
}

private func simpleResult(_ fraction: Double = 0.5) -> UsageFetchResult {
  UsageFetchResult(
    metrics: [UsageMetric(id: "session", title: "세션", usedFraction: fraction, isPrimary: true)],
    planName: "Test Plan"
  )
}

func runServiceTests() async {
  suite("JSONAccountMetadataStore와 AccountRepository")

  await test("계정 메타데이터 저장·로드 왕복과 파일 권한") {
    let root = temporaryDirectory("store")
    let fileURL = root.appendingPathComponent("Usager/accounts.json")
    let store = JSONAccountMetadataStore(fileURL: fileURL)
    let accountID = AccountID()
    let created = Date(timeIntervalSince1970: 1_800_000_000)
    let accounts = [
      ProviderAccount(
        id: accountID,
        providerID: "claude",
        label: "회사",
        options: ["authMode": "claudeCode", "configDir": "/tmp/work"],
        isEnabled: true,
        createdAt: created
      ),
      ProviderAccount(providerID: "ollama-cloud", label: "개인", createdAt: created),
    ]
    try store.saveAccounts(accounts)
    let loaded = try store.loadAccounts()
    try expectEqual(loaded.count, 2)
    try expectEqual(loaded[0].id, accountID)
    try expectEqual(loaded[0].options["configDir"], "/tmp/work")
    try expectEqual(loaded[0].isEnabled, true)
    try expectEqual(loaded[1].providerID, "ollama-cloud")

    let attributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
    let permissions = (attributes[.posixPermissions] as? NSNumber)?.intValue
    try expectEqual(permissions, 0o600)
  }

  await test("기존 디렉터리 권한을 0700으로 보정하고 임시 파일을 남기지 않는다") {
    let root = temporaryDirectory("store-perms")
    let directory = root.appendingPathComponent("Usager")
    try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
    try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: directory.path)
    let fileURL = directory.appendingPathComponent("accounts.json")
    let store = JSONAccountMetadataStore(fileURL: fileURL)
    try store.saveAccounts([ProviderAccount(providerID: "fake", label: "첫 저장")])
    try store.saveAccounts([ProviderAccount(providerID: "fake", label: "두 번째 저장")])

    let dirAttributes = try FileManager.default.attributesOfItem(atPath: directory.path)
    let dirPermissions = (dirAttributes[.posixPermissions] as? NSNumber)?.intValue
    try expectEqual(dirPermissions, 0o700)
    let fileAttributes = try FileManager.default.attributesOfItem(atPath: fileURL.path)
    let filePermissions = (fileAttributes[.posixPermissions] as? NSNumber)?.intValue
    try expectEqual(filePermissions, 0o600)
    let names = try FileManager.default.contentsOfDirectory(atPath: directory.path)
    try expectEqual(names, ["accounts.json"])
    let loaded = try store.loadAccounts()
    try expectEqual(loaded.first?.label, "두 번째 저장")
  }

  await test("파일이 없으면 빈 목록, 깨진 JSON이면 오류") {
    let root = temporaryDirectory("store-empty")
    let store = JSONAccountMetadataStore(fileURL: root.appendingPathComponent("accounts.json"))
    let emptyAccounts = try store.loadAccounts()
    try expect(emptyAccounts.isEmpty)

    writeFile(root.appendingPathComponent("accounts.json"), Data("not json".utf8))
    do {
      _ = try store.loadAccounts()
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as AccountStoreError {
      guard case .invalidFile = error else { throw ExpectationFailure(description: "invalidFile이 아닙니다") }
    }
  }

  await test("AccountRepository는 메타데이터와 비밀값을 분리한다") {
    let root = temporaryDirectory("repo")
    let store = JSONAccountMetadataStore(fileURL: root.appendingPathComponent("accounts.json"))
    let credentialsStore = InMemoryCredentialStore()
    let repository = AccountRepository(metadataStore: store, credentialStore: credentialsStore)
    let account = ProviderAccount(providerID: "fixture", label: "계정", options: ["mode": "secret"])
    try repository.saveAccounts([account])
    try repository.saveCredentials(AccountCredentials(["token": "super-secret-token"]), for: account.id)
    let loadedAccounts = try repository.loadAccounts()
    try expectEqual(loadedAccounts.count, 1)
    let loadedCredentials = try repository.credentials(for: account.id)
    try expectEqual(loadedCredentials["token"], "super-secret-token")

    let fileText = try String(contentsOf: root.appendingPathComponent("accounts.json"), encoding: .utf8)
    try expect(!fileText.contains("super-secret-token"), "메타데이터 파일에 비밀이 들어가면 안 됩니다")
    try expect(!fileText.contains("token"), "비밀 필드 이름도 메타데이터에 없어야 합니다")

    try repository.deleteAccountData(for: account.id)
    let deletedCredentials = try repository.credentials(for: account.id)
    try expect(deletedCredentials.isEmpty)
  }

  suite("UsageService")

  await test("refreshAll은 활성 계정만 조회하고 스냅샷을 캐시한다") {
    let provider = FakeProvider { _, _, _ in simpleResult(0.42) }
    let catalog = ProviderCatalog(providers: [provider])
    let credentialsStore = InMemoryCredentialStore()
    let http = StubHTTPClient { _ in response(500) }
    let now = fixedTestDate()
    let service = UsageService(catalog: catalog, credentialStore: credentialsStore, http: http, now: { now })
    let enabled1 = ProviderAccount(providerID: "fake", label: "A")
    let enabled2 = ProviderAccount(providerID: "fake", label: "B")
    let disabled = ProviderAccount(providerID: "fake", label: "C", isEnabled: false)
    await service.setAccounts([enabled1, enabled2, disabled])

    let results = await service.refreshAll()
    try expectEqual(results.count, 2)
    let cached = await service.cachedUsages()
    try expectEqual(cached.count, 2)
    let calledIDs = Set(provider.calls.map(\.id))
    try expectEqual(calledIDs, Set([enabled1.id, enabled2.id]))
    let usage = await service.cachedUsage(for: enabled1.id)
    try expectEqual(usage?.snapshot?.planName, "Test Plan")
    try expectEqual(usage?.snapshot?.metrics.first?.usedFraction, 0.42)
    try expectEqual(usage?.lastSuccessAt, now)
    try expectEqual(usage?.failure == nil, true)
    try expectEqual(usage?.isLoading, false)
  }

  await test("실패하면 이전 스냅샷을 유지하고 failure를 기록한다") {
    let clock = LockedBox<Date>(fixedTestDate())
    let mode = LockedBox<String>("ok")
    let provider = FakeProvider { _, _, context in
      if mode.get() == "fail" {
        throw UsageProviderError.authentication("토큰 만료")
      }
      return simpleResult(0.3)
    }
    let catalog = ProviderCatalog(providers: [provider])
    let service = UsageService(
      catalog: catalog,
      credentialStore: InMemoryCredentialStore(),
      http: StubHTTPClient { _ in response(500) },
      now: { clock.get() }
    )
    let account = ProviderAccount(providerID: "fake", label: "A")
    await service.setAccounts([account])

    let first = await service.refresh(account)
    let firstSuccessAt = first.lastSuccessAt
    try expect(first.failure == nil)

    mode.set("fail")
    clock.set(fixedTestDate().addingTimeInterval(60))
    let second = await service.refresh(account)
    try expectEqual(second.failure?.kind, .authentication)
    try expectEqual(second.failure?.message, "토큰 만료")
    try expectEqual(second.snapshot?.metrics.first?.usedFraction, 0.3)
    try expectEqual(second.lastSuccessAt, firstSuccessAt)
    try expectEqual(second.lastAttemptAt, clock.get())
    try expectEqual(second.hasStaleSnapshot, true)
  }

  await test("URLError 시간 초과는 network failure로 변환") {
    let provider = FakeProvider { _, _, _ in throw URLError(.timedOut) }
    let service = UsageService(
      catalog: ProviderCatalog(providers: [provider]),
      credentialStore: InMemoryCredentialStore(),
      http: StubHTTPClient { _ in response(500) },
      now: { fixedTestDate() }
    )
    let account = ProviderAccount(providerID: "fake", label: "A")
    await service.setAccounts([account])
    let usage = await service.refresh(account)
    try expectEqual(usage.failure?.kind, .network)
    try expectEqual(usage.failure?.message, "요청 시간이 초과되었습니다")
    try expect(usage.snapshot == nil)
  }

  await test("같은 계정의 동시 refresh는 한 번만 실행한다") {
    let counter = LockedBox<Int>(0)
    let provider = FakeProvider { _, _, _ in
      counter.set(counter.get() + 1)
      try await Task.sleep(nanoseconds: 120_000_000)
      return simpleResult(0.6)
    }
    let service = UsageService(
      catalog: ProviderCatalog(providers: [provider]),
      credentialStore: InMemoryCredentialStore(),
      http: StubHTTPClient { _ in response(500) },
      now: { fixedTestDate() }
    )
    let account = ProviderAccount(providerID: "fake", label: "A")
    await service.setAccounts([account])
    async let first = service.refresh(account)
    async let second = service.refresh(account)
    let results = await [first, second]
    try expectEqual(counter.get(), 1)
    try expectEqual(provider.calls.count, 1)
    try expectEqual(results[0].snapshot?.metrics.first?.usedFraction, 0.6)
    try expectEqual(results[1].snapshot?.metrics.first?.usedFraction, 0.6)
  }

  await test("updatedCredentials를 저장하고 다음 조회에 사용한다") {
    let credentialsStore = InMemoryCredentialStore()
    let account = ProviderAccount(providerID: "fake", label: "A")
    try credentialsStore.saveCredentials(AccountCredentials(["apiKey": "old-key"]), for: account.id)
    let seen = LockedBox<[String]>([])
    let provider = FakeProvider(
      credentialFields: [CredentialFieldSpec(id: "apiKey", title: "키", kind: .secret)]
    ) { _, credentials, _ in
      let value = credentials["apiKey"] ?? ""
      seen.set(seen.get() + [value])
      if value == "old-key" {
        return UsageFetchResult(metrics: [], updatedCredentials: AccountCredentials(["apiKey": "new-key"]))
      }
      return simpleResult(0.1)
    }
    let service = UsageService(
      catalog: ProviderCatalog(providers: [provider]),
      credentialStore: credentialsStore,
      http: StubHTTPClient { _ in response(500) },
      now: { fixedTestDate() }
    )
    await service.setAccounts([account])
    _ = await service.refresh(account)
    try expectEqual(try credentialsStore.loadCredentials(for: account.id)["apiKey"], "new-key")
    let second = await service.refresh(account)
    try expectEqual(second.failure == nil, true)
    try expectEqual(seen.get(), ["old-key", "new-key"])
  }

  await test("필수 자격 증명이 없으면 provider를 호출하지 않고 configuration failure") {
    let provider = FakeProvider(
      credentialFields: [CredentialFieldSpec(id: "apiKey", title: "API 키", kind: .secret)]
    ) { _, _, _ in simpleResult() }
    let service = UsageService(
      catalog: ProviderCatalog(providers: [provider]),
      credentialStore: InMemoryCredentialStore(),
      http: StubHTTPClient { _ in response(500) },
      now: { fixedTestDate() }
    )
    let account = ProviderAccount(providerID: "fake", label: "A")
    await service.setAccounts([account])
    let usage = await service.refresh(account)
    try expectEqual(usage.failure?.kind, .configuration)
    try expect(usage.failure?.message.contains("API 키") == true)
    try expectEqual(provider.calls.count, 0)
  }

  await test("등록되지 않은 Provider는 configuration failure") {
    let service = UsageService(
      catalog: ProviderCatalog(providers: []),
      credentialStore: InMemoryCredentialStore(),
      http: StubHTTPClient { _ in response(500) },
      now: { fixedTestDate() }
    )
    let account = ProviderAccount(providerID: "missing", label: "A")
    await service.setAccounts([account])
    let usage = await service.refresh(account)
    try expectEqual(usage.failure?.kind, .configuration)
    try expect(usage.failure?.message.contains("등록되지 않은 Provider") == true)
  }

  await test("previewFetch는 자격 증명을 전달하지만 캐시·저장하지 않는다") {
    let seen = LockedBox<AccountCredentials>(AccountCredentials())
    let provider = FakeProvider { _, credentials, _ in
      seen.set(credentials)
      return UsageFetchResult(
        metrics: [UsageMetric(id: "session", title: "세션", usedFraction: 0.2, isPrimary: true)],
        updatedCredentials: AccountCredentials(["apiKey": "rotated"])
      )
    }
    let credentialsStore = InMemoryCredentialStore()
    let service = UsageService(
      catalog: ProviderCatalog(providers: [provider]),
      credentialStore: credentialsStore,
      http: StubHTTPClient { _ in response(500) },
      now: { fixedTestDate() }
    )
    let account = ProviderAccount(providerID: "fake", label: "미리보기")
    let preview = await service.previewFetch(account: account, credentials: AccountCredentials(["apiKey": "candidate"]))
    try expectEqual(preview.usage.failure == nil, true)
    try expectEqual(preview.usage.snapshot?.metrics.first?.usedFraction, 0.2)
    try expectEqual(preview.updatedCredentials?["apiKey"], "rotated")
    try expectEqual(seen.get()["apiKey"], "candidate")
    let previewStored = try credentialsStore.loadCredentials(for: account.id)
    try expect(previewStored.isEmpty)
    let cached = await service.cachedUsages()
    try expect(cached.isEmpty)
  }

  await test("setAccounts는 삭제된 계정 캐시를 정리한다") {
    let provider = FakeProvider { _, _, _ in simpleResult(0.5) }
    let service = UsageService(
      catalog: ProviderCatalog(providers: [provider]),
      credentialStore: InMemoryCredentialStore(),
      http: StubHTTPClient { _ in response(500) },
      now: { fixedTestDate() }
    )
    let a = ProviderAccount(providerID: "fake", label: "A")
    let b = ProviderAccount(providerID: "fake", label: "B")
    await service.setAccounts([a, b])
    _ = await service.refreshAll()
    await service.setAccounts([b])
    let cached = await service.cachedUsages()
    try expectEqual(Set(cached.map(\.accountID)), Set([b.id]))
  }

  await test("조회 중 계정이 삭제되면 회전된 자격 증명을 저장하지 않는다") {
    let credentialsStore = InMemoryCredentialStore()
    let account = ProviderAccount(providerID: "fake", label: "A")
    try credentialsStore.saveCredentials(AccountCredentials(["apiKey": "old"]), for: account.id)
    let provider = FakeProvider { _, _, _ in
      try await Task.sleep(nanoseconds: 120_000_000)
      return UsageFetchResult(metrics: [], updatedCredentials: AccountCredentials(["apiKey": "rotated"]))
    }
    let service = UsageService(
      catalog: ProviderCatalog(providers: [provider]),
      credentialStore: credentialsStore,
      http: StubHTTPClient { _ in response(500) },
      now: { fixedTestDate() }
    )
    await service.setAccounts([account])
    async let pending = service.refresh(account)
    try await Task.sleep(nanoseconds: 30_000_000)
    await service.setAccounts([])
    _ = await pending
    let stored = try credentialsStore.loadCredentials(for: account.id)
    try expectEqual(stored["apiKey"], "old")
    let cached = await service.cachedUsages()
    try expect(cached.isEmpty)
  }

  await test("조회 중 사용자가 자격 증명을 바꾸면 회전 저장이 덮어쓰지 않는다") {
    let credentialsStore = InMemoryCredentialStore()
    let account = ProviderAccount(providerID: "fake", label: "A")
    try credentialsStore.saveCredentials(AccountCredentials(["apiKey": "old"]), for: account.id)
    let provider = FakeProvider { _, _, _ in
      try await Task.sleep(nanoseconds: 120_000_000)
      return UsageFetchResult(metrics: [], updatedCredentials: AccountCredentials(["apiKey": "rotated"]))
    }
    let service = UsageService(
      catalog: ProviderCatalog(providers: [provider]),
      credentialStore: credentialsStore,
      http: StubHTTPClient { _ in response(500) },
      now: { fixedTestDate() }
    )
    await service.setAccounts([account])
    async let pending = service.refresh(account)
    try await Task.sleep(nanoseconds: 30_000_000)
    try credentialsStore.saveCredentials(AccountCredentials(["apiKey": "user-new"]), for: account.id)
    _ = await pending
    let stored = try credentialsStore.loadCredentials(for: account.id)
    try expectEqual(stored["apiKey"], "user-new")
  }

  await test("회전 자격 증명과 함께 실패해도 저장된 자격 증명은 갱신한다") {
    let credentialsStore = InMemoryCredentialStore()
    let account = ProviderAccount(providerID: "fake", label: "A")
    try credentialsStore.saveCredentials(AccountCredentials(["sessionKey": "old"]), for: account.id)
    let provider = FakeProvider(
      credentialFields: [CredentialFieldSpec(id: "sessionKey", title: "세션 키", kind: .secret)]
    ) { _, _, _ in
      throw UsageCredentialRotationError(
        underlying: UsageProviderError.rateLimited(message: "slow down", retryAfter: 30),
        updatedCredentials: AccountCredentials(["sessionKey": "rotated"])
      )
    }
    let service = UsageService(
      catalog: ProviderCatalog(providers: [provider]),
      credentialStore: credentialsStore,
      http: StubHTTPClient { _ in response(500) },
      now: { fixedTestDate() }
    )
    await service.setAccounts([account])
    let usage = await service.refresh(account)
    try expectEqual(usage.failure?.kind, .rateLimited)
    try expect(usage.snapshot == nil)
    let stored = try credentialsStore.loadCredentials(for: account.id)
    try expectEqual(stored["sessionKey"], "rotated")
  }

  suite("UsageFormatter.countdown과 보조 함수")
  await test("clock 형식") {
    let date = FlexibleISO8601.date(from: "2026-12-17T14:03:00Z")!
    // 시간대에 따라 달라질 수 있으므로 HH:mm 형태만 확인한다.
    let text = UsageFormatter.clock(date)
    try expectEqual(text.count, 5)
    try expect(text.contains(":"))
  }
}

private func fixedTestDate() -> Date {
  FlexibleISO8601.date(from: "2026-12-17T00:00:00Z")!
}
