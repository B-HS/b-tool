import Combine
import Foundation
import UsageCore

public struct DockPlacementStatus: Equatable, Sendable {
  public var usesPreciseDockFrame: Bool
  public var isAccessibilityTrusted: Bool
  public var summary: String

  public init(usesPreciseDockFrame: Bool, isAccessibilityTrusted: Bool, summary: String) {
    self.usesPreciseDockFrame = usesPreciseDockFrame
    self.isAccessibilityTrusted = isAccessibilityTrusted
    self.summary = summary
  }
}

@MainActor
public final class AppState: ObservableObject {
  public static let defaultRefreshInterval: TimeInterval = 60

  @Published public private(set) var accounts: [ProviderAccount] = []
  @Published public private(set) var usages: [AccountID: AccountUsage] = [:]
  @Published public private(set) var isRefreshing = false
  @Published public private(set) var lastRefreshAt: Date?
  @Published public private(set) var nextRefreshAt: Date?
  @Published public var selectedAccountID: AccountID?
  @Published public private(set) var layoutRevision = 0
  @Published public private(set) var lastAccountError: String?
  @Published public private(set) var dockPlacementStatus: DockPlacementStatus?
  @Published public private(set) var providerDescriptors: [ProviderDescriptor]
  @Published public var panelSide: PanelSide {
    didSet {
      defaults.set(panelSide.rawValue, forKey: Keys.panelSide)
      bumpLayout()
    }
  }
  @Published public var isPanelVisible: Bool {
    didSet {
      defaults.set(isPanelVisible, forKey: Keys.panelVisible)
      bumpLayout()
    }
  }
  @Published public var panelHeightOverride: CGFloat?
  @Published public private(set) var dockPanelHeight: CGFloat = 0
  @Published public private(set) var panelHorizontalOffset: CGFloat = 0
  @Published public private(set) var isPanelOnScreen = false
  @Published public private(set) var panelOpacity: Double
  @Published public private(set) var refreshInterval: TimeInterval

  @MainActor public var requestDockAccessAction: (() -> Void)?

  private enum Keys {
    static let panelSide = "usager.panelSide"
    static let panelVisible = "usager.panelVisible"
    static let panelHeightOverride = "usager.panelHeightOverride"
    static let panelHorizontalOffset = "usager.panelHorizontalOffset"
    static let panelOpacity = "usager.panelOpacity"
    static let refreshInterval = "usager.refreshInterval"
  }

  private let catalog: ProviderCatalog
  private let repository: AccountRepository
  private let http: any HTTPClient
  private let defaults: UserDefaults
  private let now: @Sendable () -> Date
  private let service: UsageService
  private var schedulerTask: Task<Void, Never>?
  private var pendingFollowUpReason: RefreshReason?

  public init(
    catalog: ProviderCatalog,
    repository: AccountRepository,
    http: any HTTPClient,
    defaults: UserDefaults = .standard,
    now: @escaping @Sendable () -> Date = { Date() },
    refreshInterval: TimeInterval = 60,
    loadPersistedAccounts: Bool = true
  ) {
    self.catalog = catalog
    self.repository = repository
    self.http = http
    self.defaults = defaults
    self.now = now
    let storedInterval = defaults.object(forKey: Keys.refreshInterval) as? Double ?? 0
    if refreshInterval == AppState.defaultRefreshInterval, storedInterval >= 15 {
      self.refreshInterval = storedInterval
    } else {
      self.refreshInterval = max(0.05, refreshInterval)
    }
    self.providerDescriptors = catalog.descriptors
    self.service = UsageService(catalog: catalog, credentialStore: repository, http: http, now: now)
    let storedSide = defaults.string(forKey: Keys.panelSide).flatMap(PanelSide.init(rawValue:)) ?? .auto
    self.panelSide = storedSide
    let storedVisible = defaults.object(forKey: Keys.panelVisible) as? Bool ?? true
    self.isPanelVisible = storedVisible
    let storedHeight = defaults.double(forKey: Keys.panelHeightOverride)
    self.panelHeightOverride = storedHeight > 0 ? CGFloat(storedHeight) : nil
    let storedOffset = defaults.double(forKey: Keys.panelHorizontalOffset)
    self.panelHorizontalOffset = storedOffset.isFinite ? CGFloat(storedOffset) : 0
    let storedOpacity = defaults.object(forKey: Keys.panelOpacity) as? Double ?? 1.0
    self.panelOpacity = min(max(storedOpacity.isFinite ? storedOpacity : 1.0, 0.4), 1.0)
    if loadPersistedAccounts {
      loadAccounts()
    }
  }

  // MARK: - Provider registry

  @discardableResult
  public func registerProvider(_ provider: any UsageProvider) -> ProviderDescriptor {
    catalog.register(provider)
    providerDescriptors = catalog.descriptors
    bumpLayout()
    return provider.descriptor
  }

  public func providerDescriptor(for id: ProviderID) -> ProviderDescriptor? {
    providerDescriptors.first { $0.id == id }
  }

  public func autoImportSources(for providerID: ProviderID) -> [AutoImportSource] {
    catalog.importer(for: providerID)?.autoImportSources ?? []
  }

  // MARK: - Scheduler

  public func start() {
    guard schedulerTask == nil else { return }
    schedulerTask = Task { [weak self] in
      guard let self else { return }
      await self.service.setAccounts(self.accounts)
      while !Task.isCancelled {
        let deadline = self.now().addingTimeInterval(self.refreshInterval)
        self.nextRefreshAt = deadline
        await self.refreshNow(reason: .timer)
        let remaining = deadline.timeIntervalSince(self.now())
        if remaining > 0 {
          try? await Task.sleep(nanoseconds: UInt64(remaining * 1_000_000_000))
        }
      }
    }
  }

  public func stop() {
    schedulerTask?.cancel()
    schedulerTask = nil
  }

  public func refreshNow(reason: RefreshReason = .manual) async {
    if isRefreshing {
      if reason != .timer {
        pendingFollowUpReason = reason
      }
      return
    }

    let snapshotAccounts = accounts
    guard snapshotAccounts.contains(where: \.isEnabled) else {
      await service.setAccounts(snapshotAccounts)
      lastRefreshAt = now()
      pendingFollowUpReason = nil
      return
    }

    isRefreshing = true
    await service.setAccounts(snapshotAccounts)
    let results = await service.refreshAll()
    let validIDs = Set(accounts.map(\.id))
    var updatedUsages = usages.filter { validIDs.contains($0.key) }
    for result in results where validIDs.contains(result.accountID) {
      updatedUsages[result.accountID] = result
    }
    usages = updatedUsages
    isRefreshing = false
    lastRefreshAt = now()

    if let followUp = pendingFollowUpReason {
      pendingFollowUpReason = nil
      await refreshNow(reason: followUp)
    }
  }

  // MARK: - Accounts

  private func bumpLayout() {
    layoutRevision &+= 1
  }

  public func loadAccounts() {
    do {
      accounts = try repository.loadAccounts()
      lastAccountError = nil
    } catch {
      accounts = []
      lastAccountError = String(localized: "계정 목록을 읽지 못했습니다: \(userMessage(error))")
    }
    bumpLayout()
  }

  private func cleanedOptions(_ options: [String: String], descriptor: ProviderDescriptor) -> [String: String] {
    var cleaned: [String: String] = [:]
    for field in descriptor.credentialFields where field.isOptionField {
      let value = options[field.id]?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
      if !value.isEmpty {
        cleaned[field.id] = value
      }
    }
    return cleaned
  }

  private func cleanedCredentials(
    _ credentials: AccountCredentials,
    descriptor: ProviderDescriptor,
    account: ProviderAccount
  ) -> AccountCredentials {
    var cleaned = AccountCredentials()
    for field in descriptor.credentialFields where field.isSecret && descriptor.isVisible(field, in: account) {
      if let value = credentials[field.id]?.trimmingCharacters(in: .whitespacesAndNewlines), !value.isEmpty {
        cleaned[field.id] = value
      }
    }
    return cleaned
  }

  @discardableResult
  public func addAccount(
    providerID: ProviderID,
    label: String,
    options: [String: String],
    credentials: AccountCredentials
  ) throws -> ProviderAccount {
    guard let descriptor = providerDescriptor(for: providerID) else {
      throw UsageProviderError.configuration(String(localized: "등록되지 않은 Provider입니다: \(providerID.rawValue)"))
    }
    let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
    let account = ProviderAccount(
      providerID: providerID,
      label: trimmedLabel.isEmpty ? descriptor.displayName : trimmedLabel,
      options: cleanedOptions(options, descriptor: descriptor),
      isEnabled: true,
      createdAt: now()
    )
    let cleaned = cleanedCredentials(credentials, descriptor: descriptor, account: account)
    try CredentialValidation.validate(account: account, credentials: cleaned, descriptor: descriptor)

    let newAccounts = accounts + [account]
    if !cleaned.isEmpty {
      try repository.saveCredentials(cleaned, for: account.id)
    }
    do {
      try repository.saveAccounts(newAccounts)
    } catch {
      try? repository.deleteCredentials(for: account.id)
      throw error
    }
    accounts = newAccounts
    lastAccountError = nil
    bumpLayout()
    scheduleAccountRefresh()
    return account
  }

  public func updateAccount(
    _ account: ProviderAccount,
    label: String,
    options: [String: String],
    credentials: AccountCredentials
  ) throws {
    guard let descriptor = providerDescriptor(for: account.providerID) else {
      throw UsageProviderError.configuration(String(localized: "등록되지 않은 Provider입니다: \(account.providerID.rawValue)"))
    }
    guard let index = accounts.firstIndex(where: { $0.id == account.id }) else {
      throw UsageProviderError.configuration(String(localized: "수정할 계정을 찾지 못했습니다."))
    }
    let trimmedLabel = label.trimmingCharacters(in: .whitespacesAndNewlines)
    var updated = account
    updated.label = trimmedLabel.isEmpty ? descriptor.displayName : trimmedLabel
    updated.options = cleanedOptions(options, descriptor: descriptor)
    let cleaned = cleanedCredentials(credentials, descriptor: descriptor, account: updated)
    try CredentialValidation.validate(account: updated, credentials: cleaned, descriptor: descriptor)

    let previousCredentials = (try? repository.credentials(for: account.id)) ?? AccountCredentials()
    if cleaned.isEmpty {
      try repository.deleteCredentials(for: account.id)
    } else {
      try repository.saveCredentials(cleaned, for: account.id)
    }
    var newAccounts = accounts
    newAccounts[index] = updated
    do {
      try repository.saveAccounts(newAccounts)
    } catch {
      if previousCredentials.isEmpty {
        try? repository.deleteCredentials(for: account.id)
      } else {
        try? repository.saveCredentials(previousCredentials, for: account.id)
      }
      throw error
    }
    accounts = newAccounts
    lastAccountError = nil
    bumpLayout()
    scheduleAccountRefresh()
  }

  public func deleteAccount(_ account: ProviderAccount) {
    let newAccounts = accounts.filter { $0.id != account.id }
    do {
      try repository.saveAccounts(newAccounts)
    } catch {
      lastAccountError = String(localized: "계정을 삭제하지 못했습니다: \(userMessage(error))")
      return
    }
    var credentialDeleteError: Error?
    do {
      try repository.deleteCredentials(for: account.id)
    } catch {
      credentialDeleteError = error
    }
    accounts = newAccounts
    usages.removeValue(forKey: account.id)
    if selectedAccountID == account.id {
      selectedAccountID = nil
    }
    if let credentialDeleteError {
      lastAccountError = String(localized: "계정은 삭제했지만 Keychain 자격 증명을 지우지 못했습니다: \(userMessage(credentialDeleteError))")
    } else {
      lastAccountError = nil
    }
    bumpLayout()
    Task { [weak self] in
      await self?.service.setAccounts(newAccounts)
    }
  }

  public func setAccountEnabled(_ account: ProviderAccount, isEnabled: Bool) {
    guard let index = accounts.firstIndex(where: { $0.id == account.id }) else { return }
    var updated = accounts[index]
    updated.isEnabled = isEnabled
    var newAccounts = accounts
    newAccounts[index] = updated
    do {
      try repository.saveAccounts(newAccounts)
    } catch {
      lastAccountError = String(localized: "계정 상태를 저장하지 못했습니다: \(userMessage(error))")
      return
    }
    accounts = newAccounts
    lastAccountError = nil
    bumpLayout()
    if isEnabled {
      scheduleAccountRefresh()
    } else {
      if selectedAccountID == account.id {
        selectedAccountID = nil
      }
      Task { [weak self] in
        await self?.service.setAccounts(newAccounts)
      }
    }
  }

  private func scheduleAccountRefresh() {
    Task { [weak self] in
      guard let self else { return }
      await self.refreshAfterAccountChange()
    }
  }

  private func refreshAfterAccountChange() async {
    await service.setAccounts(accounts)
    await refreshNow(reason: .accountsChanged)
  }

  public func credentials(for account: ProviderAccount) throws -> AccountCredentials {
    try repository.credentials(for: account.id)
  }

  public func importAccount(providerID: ProviderID, sourceID: String) async throws -> ImportedAccount {
    guard let importer = catalog.importer(for: providerID) else {
      throw UsageProviderError.unsupported(String(localized: "이 Provider는 자동 가져오기를 지원하지 않습니다."))
    }
    let context = ProviderContext(http: http, now: now, timeout: 20)
    return try await importer.importAccount(from: sourceID, context: context)
  }

  public func importAccounts(providerID: ProviderID, sourceID: String) async throws -> [ImportedAccount] {
    guard let importer = catalog.importer(for: providerID) else {
      throw UsageProviderError.unsupported(String(localized: "이 Provider는 자동 가져오기를 지원하지 않습니다."))
    }
    let context = ProviderContext(http: http, now: now, timeout: 20)
    let existing = accounts.filter { $0.providerID == providerID }
    return try await importer.importAccounts(from: sourceID, context: context, existingAccounts: existing)
  }

  @discardableResult
  public func addImportedAccounts(
    providerID: ProviderID,
    imported: [ImportedAccount]
  ) throws -> [ProviderAccount] {
    guard let descriptor = providerDescriptor(for: providerID) else {
      throw UsageProviderError.configuration(String(localized: "등록되지 않은 Provider입니다: \(providerID.rawValue)"))
    }
    guard !imported.isEmpty else { return [] }

    var newAccounts: [ProviderAccount] = []
    var credentialsByAccount: [(id: AccountID, credentials: AccountCredentials)] = []
    for item in imported {
      let trimmedLabel = item.suggestedLabel.trimmingCharacters(in: .whitespacesAndNewlines)
      let account = ProviderAccount(
        providerID: providerID,
        label: trimmedLabel.isEmpty ? descriptor.displayName : trimmedLabel,
        options: cleanedOptions(item.options, descriptor: descriptor),
        isEnabled: true,
        createdAt: now()
      )
      let cleaned = cleanedCredentials(item.credentials, descriptor: descriptor, account: account)
      try CredentialValidation.validate(account: account, credentials: cleaned, descriptor: descriptor)
      newAccounts.append(account)
      credentialsByAccount.append((account.id, cleaned))
    }

    var savedCredentialIDs: [AccountID] = []
    do {
      for item in credentialsByAccount where !item.credentials.isEmpty {
        try repository.saveCredentials(item.credentials, for: item.id)
        savedCredentialIDs.append(item.id)
      }
      try repository.saveAccounts(accounts + newAccounts)
    } catch {
      for accountID in savedCredentialIDs {
        try? repository.deleteCredentials(for: accountID)
      }
      throw error
    }

    accounts = accounts + newAccounts
    lastAccountError = nil
    bumpLayout()
    scheduleAccountRefresh()
    return newAccounts
  }

  public func testConnection(account: ProviderAccount, credentials: AccountCredentials) async -> UsagePreviewResult {
    await service.previewFetch(account: account, credentials: credentials)
  }

  public func reportAccountError(_ message: String) {
    lastAccountError = message
  }

  public func clearAccountError() {
    lastAccountError = nil
  }

  // MARK: - Presentation

  public var panelModel: PanelModel {
    PanelModelBuilder.build(
      accounts: accounts,
      descriptors: providerDescriptors,
      usages: usages,
      isRefreshing: isRefreshing,
      lastRefreshAt: lastRefreshAt,
      nextRefreshAt: nextRefreshAt
    )
  }

  public func card(for accountID: AccountID) -> AccountCardModel? {
    guard let account = accounts.first(where: { $0.id == accountID }) else { return nil }
    let descriptor = providerDescriptor(for: account.providerID)
    let usage = usages[accountID] ?? AccountUsage(accountID: account.id, providerID: account.providerID)
    let isLoading = usage.isLoading || (isRefreshing && usage.snapshot == nil && account.isEnabled)
    return AccountCardModel(account: account, provider: descriptor, usage: usage, isLoading: isLoading)
  }

  public func toggleSelection(_ accountID: AccountID) {
    if selectedAccountID == accountID {
      selectedAccountID = nil
    } else {
      selectedAccountID = accountID
    }
  }

  public func setPanelHeightOverride(_ height: CGFloat?) {
    let clamped: CGFloat?
    if let height, height.isFinite {
      clamped = min(max(height, 24), 200)
    } else {
      clamped = nil
    }
    guard panelHeightOverride != clamped else { return }
    panelHeightOverride = clamped
    if let clamped {
      defaults.set(Double(clamped), forKey: Keys.panelHeightOverride)
    } else {
      defaults.removeObject(forKey: Keys.panelHeightOverride)
    }
    bumpLayout()
  }

  public var isHeightSynced: Bool {
    panelHeightOverride == nil
  }

  public func setHeightSynced(_ synced: Bool) {
    if synced {
      setPanelHeightOverride(nil)
    } else if panelHeightOverride == nil {
      let current = dockPanelHeight > 0 ? dockPanelHeight : 34
      setPanelHeightOverride(current)
    }
  }

  public func setDockPanelHeight(_ height: CGFloat) {
    guard height.isFinite, height > 0 else { return }
    if abs(dockPanelHeight - height) > 0.01 {
      dockPanelHeight = height
    }
  }

  public func setPanelOnScreen(_ onScreen: Bool) {
    guard isPanelOnScreen != onScreen else { return }
    isPanelOnScreen = onScreen
  }

  public func setPanelOpacity(_ value: Double) {
    guard value.isFinite else { return }
    let clamped = min(max(value, 0.4), 1.0)
    guard abs(panelOpacity - clamped) > 0.0001 else { return }
    panelOpacity = clamped
    defaults.set(clamped, forKey: Keys.panelOpacity)
  }

  public func setRefreshInterval(_ seconds: TimeInterval) {
    guard seconds.isFinite else { return }
    let clamped = min(max(seconds, 15), 3600)
    guard abs(refreshInterval - clamped) > 0.001 else { return }
    refreshInterval = clamped
    defaults.set(clamped, forKey: Keys.refreshInterval)
    if schedulerTask != nil {
      schedulerTask?.cancel()
      schedulerTask = nil
      start()
    }
  }

  public func setPanelHorizontalOffset(_ offset: CGFloat) {
    let clamped: CGFloat = offset.isFinite ? min(max(offset, -4000), 4000) : 0
    guard panelHorizontalOffset != clamped else { return }
    panelHorizontalOffset = clamped
    defaults.set(Double(clamped), forKey: Keys.panelHorizontalOffset)
    bumpLayout()
  }

  public func setDockPlacementStatus(_ status: DockPlacementStatus?) {
    if dockPlacementStatus != status {
      dockPlacementStatus = status
    }
  }
}

public func userMessage(_ error: Error) -> String {
  if let providerError = error as? UsageProviderError {
    return providerError.message
  }
  return error.localizedDescription
}
