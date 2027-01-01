import Foundation
import UsageCore

/// Claude Code statusLine 훅 데이터를 로컬에서만 읽고 쓰는 환경.
/// OAuth 자격 증명·Keychain·외부 네트워크에는 접근하지 않는다.
public struct ClaudeStatusLineEnvironment: Sendable {
  public var cacheDirectory: String
  public var helperInstallPath: String
  public var bundledHelperPath: String?
  public var homeDirectory: String
  public var shellConfigPaths: [String]
  public var fileExists: @Sendable (String) -> Bool
  public var readFile: @Sendable (String) throws -> Data
  public var listFiles: @Sendable (String) throws -> [String]
  public var modificationDate: @Sendable (String) -> Date?
  public var writeFile: @Sendable (String, Data) throws -> Void
  public var deleteFile: @Sendable (String) -> Void
  public var copyFile: @Sendable (String, String) throws -> Void

  public init(
    cacheDirectory: String,
    helperInstallPath: String,
    bundledHelperPath: String?,
    homeDirectory: String = NSHomeDirectory(),
    shellConfigPaths: [String]? = nil
  ) {
    self.cacheDirectory = cacheDirectory
    self.helperInstallPath = helperInstallPath
    self.bundledHelperPath = bundledHelperPath
    self.homeDirectory = homeDirectory
    self.shellConfigPaths = shellConfigPaths
      ?? ClaudeProfileDiscovery.defaultShellConfigPaths(homeDirectory: homeDirectory)
    self.fileExists = { FileManager.default.fileExists(atPath: $0) }
    self.readFile = { try Data(contentsOf: URL(fileURLWithPath: $0)) }
    self.listFiles = { try FileManager.default.contentsOfDirectory(atPath: $0) }
    self.modificationDate = { path in
      (try? FileManager.default.attributesOfItem(atPath: path)[.modificationDate]) as? Date
    }
    self.writeFile = { path, data in
      try ClaudeStatusLineEnvironment.writeAtomically(path: path, data: data)
    }
    self.deleteFile = { path in
      if FileManager.default.fileExists(atPath: path) {
        try? FileManager.default.removeItem(atPath: path)
      }
    }
    self.copyFile = { source, destination in
      let fileManager = FileManager.default
      let parent = (destination as NSString).deletingLastPathComponent
      try fileManager.createDirectory(
        atPath: parent,
        withIntermediateDirectories: true,
        attributes: [.posixPermissions: 0o700]
      )
      if fileManager.fileExists(atPath: destination) {
        try fileManager.removeItem(atPath: destination)
      }
      try fileManager.copyItem(atPath: source, toPath: destination)
      try? fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: destination)
    }
  }

  public static func live(
    homeDirectory: String = NSHomeDirectory(),
    bundledHelperPath: String? = ClaudeStatusLineEnvironment.discoverBundledHelper()
  ) -> ClaudeStatusLineEnvironment {
    let appSupport = homeDirectory + "/Library/Application Support/Usager"
    let cacheDirectory = ProcessInfo.processInfo.environment["USAGER_CLAUDE_STATUSLINE_DIR"]
      ?? (appSupport + "/claude-statusline")
    return ClaudeStatusLineEnvironment(
      cacheDirectory: cacheDirectory,
      helperInstallPath: appSupport + "/bin/usager-statusline",
      bundledHelperPath: bundledHelperPath,
      homeDirectory: homeDirectory
    )
  }

  public func defaultConfigDir() -> String {
    ClaudeProfilePaths.defaultConfigDir(homeDirectory: homeDirectory)
  }

  public func settingsFilePath(forConfigDir configDir: String) -> String {
    ClaudeProfilePaths.settingsFilePath(configDir: configDir)
  }

  public func delegateFilePath(forConfigDir configDir: String) -> String {
    ClaudeProfilePaths.delegateFilePath(
      helperInstallPath: helperInstallPath,
      configDir: configDir,
      homeDirectory: homeDirectory
    )
  }

  public func cacheDirectory(forConfigDir configDir: String) -> String {
    ClaudeProfilePaths.cacheDirectory(
      base: cacheDirectory,
      configDir: configDir,
      homeDirectory: homeDirectory
    )
  }

  public static func discoverBundledHelper() -> String? {
    var candidates: [String] = []
    candidates.append(
      Bundle.main.bundleURL
        .appendingPathComponent("Contents")
        .appendingPathComponent("Helpers")
        .appendingPathComponent("usager-statusline")
        .path
    )
    if let executableURL = Bundle.main.executableURL {
      candidates.append(executableURL.deletingLastPathComponent().appendingPathComponent("usager-statusline").path)
    }
    if let firstArgument = CommandLine.arguments.first, firstArgument.contains("/") {
      let directory = (firstArgument as NSString).deletingLastPathComponent
      candidates.append(directory + "/usager-statusline")
    }
    return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
  }

  private static func writeAtomically(path: String, data: Data) throws {
    let fileManager = FileManager.default
    let parent = (path as NSString).deletingLastPathComponent
    if !parent.isEmpty, !fileManager.fileExists(atPath: parent) {
      try fileManager.createDirectory(
        atPath: parent,
        withIntermediateDirectories: true,
        attributes: [.posixPermissions: 0o700]
      )
    }
    let tempPath = parent + "/." + UUID().uuidString + ".tmp"
    guard fileManager.createFile(
      atPath: tempPath,
      contents: data,
      attributes: [.posixPermissions: 0o600]
    ) else {
      throw NSError(domain: "usager-statusline", code: 2, userInfo: [NSLocalizedDescriptionKey: String(localized: "임시 파일을 만들지 못했습니다")])
    }
    try? fileManager.setAttributes([.posixPermissions: 0o600], ofItemAtPath: tempPath)
    if fileManager.fileExists(atPath: path) {
      _ = try fileManager.replaceItemAt(
        URL(fileURLWithPath: path),
        withItemAt: URL(fileURLWithPath: tempPath)
      )
    } else {
      try fileManager.moveItem(atPath: tempPath, toPath: path)
    }
  }
}

public struct ClaudeStatusLinePayload: Equatable, Sendable {
  public var sessionID: String?
  public var sessionName: String?
  public var modelDisplayName: String?
  public var modelID: String?
  public var contextInputTokens: Double?
  public var contextOutputTokens: Double?
  public var contextWindowSize: Double?
  public var contextUsedPercent: Double?
  public var totalCostUSD: Double?
  public var fiveHourUsedPercent: Double?
  public var fiveHourResetsAt: Date?
  public var sevenDayUsedPercent: Double?
  public var sevenDayResetsAt: Date?
  public var spendLimitUsedPercent: Double?
  public var spendLimitResetsAt: Date?
  public var spendLimitUsedUSD: Double?
  public var spendLimitLimitUSD: Double?
  public var spendLimitPeriod: String?

  public init() {}
}

/// Claude Code 공식 statusLine 입력 JSON 스키마를 관대하게 해석한다.
public enum ClaudeStatusLineParser {
  public static func parse(data: Data) -> ClaudeStatusLinePayload? {
    guard let object = try? JSONSerialization.jsonObject(with: data),
          let root = object as? [String: Any] else {
      return nil
    }
    return parse(object: root)
  }

  public static func parse(object: [String: Any]) -> ClaudeStatusLinePayload {
    var payload = ClaudeStatusLinePayload()
    payload.sessionID = JSONValue.string(object["session_id"])
    payload.sessionName = JSONValue.string(object["session_name"])

    if let model = object["model"] as? [String: Any] {
      payload.modelDisplayName = JSONValue.string(model["display_name"])
      payload.modelID = JSONValue.string(model["id"])
    }

    if let context = object["context_window"] as? [String: Any] {
      payload.contextInputTokens = JSONValue.double(context["total_input_tokens"])
      payload.contextOutputTokens = JSONValue.double(context["total_output_tokens"])
      payload.contextWindowSize = JSONValue.double(context["context_window_size"])
      payload.contextUsedPercent = JSONValue.double(context["used_percentage"])
    }

    if let cost = object["cost"] as? [String: Any] {
      payload.totalCostUSD = JSONValue.double(cost["total_cost_usd"])
    }

    if let rateLimits = object["rate_limits"] as? [String: Any] {
      if let fiveHour = rateLimits["five_hour"] as? [String: Any] {
        payload.fiveHourUsedPercent = JSONValue.double(fiveHour["used_percentage"])
        payload.fiveHourResetsAt = JSONValue.double(fiveHour["resets_at"]).map { FlexibleISO8601.date(fromEpoch: $0) }
      }
      if let sevenDay = rateLimits["seven_day"] as? [String: Any] {
        payload.sevenDayUsedPercent = JSONValue.double(sevenDay["used_percentage"])
        payload.sevenDayResetsAt = JSONValue.double(sevenDay["resets_at"]).map { FlexibleISO8601.date(fromEpoch: $0) }
      }
      if let spend = rateLimits["spend_limit"] as? [String: Any] {
        payload.spendLimitUsedPercent = JSONValue.double(spend["used_percentage"])
        payload.spendLimitResetsAt = JSONValue.double(spend["resets_at"]).map { FlexibleISO8601.date(fromEpoch: $0) }
        payload.spendLimitUsedUSD = JSONValue.double(spend["used_usd"])
        payload.spendLimitLimitUSD = JSONValue.double(spend["limit_usd"])
        payload.spendLimitPeriod = JSONValue.string(spend["period"])
      }
    }
    return payload
  }
}

public enum ClaudeStatusLineMetrics {
  public static func metrics(from payload: ClaudeStatusLinePayload) -> [UsageMetric] {
    var metrics: [UsageMetric] = []

    // Claude Code rate_limits: Pro/Max는 five_hour+seven_day, Ultra는 seven_day만 온다.
    // 한도 지표를 먼저 배치하고 첫 번째 한도를 주 지표로 삼는다.
    if let percent = payload.fiveHourUsedPercent {
      metrics.append(UsageMetric(
        id: "rate-five-hour",
        title: String(localized: "세션 (5시간)"),
        usedFraction: percent / 100,
        resetsAt: payload.fiveHourResetsAt,
        window: 5 * 3600
      ))
    }
    if let percent = payload.sevenDayUsedPercent {
      metrics.append(UsageMetric(
        id: "rate-seven-day",
        title: String(localized: "주간"),
        usedFraction: percent / 100,
        resetsAt: payload.sevenDayResetsAt,
        window: 7 * 86400
      ))
    }
    if let percent = payload.spendLimitUsedPercent {
      var detail: String?
      if let used = payload.spendLimitUsedUSD, let limit = payload.spendLimitLimitUSD {
        let period = payload.spendLimitPeriod.map { " (\($0))" } ?? ""
        detail = "\(usd(used)) / \(usd(limit))\(period)"
      }
      metrics.append(UsageMetric(
        id: "spend-limit",
        title: String(localized: "지출 한도"),
        usedFraction: percent / 100,
        resetsAt: payload.spendLimitResetsAt,
        detail: detail
      ))
    }
    if !metrics.isEmpty {
      metrics[0].isPrimary = true
    }

    var contextFraction: Double?
    if let used = payload.contextInputTokens, let size = payload.contextWindowSize, size > 0 {
      contextFraction = used / size
    } else if let percent = payload.contextUsedPercent {
      contextFraction = percent / 100
    }
    var contextDetail: String?
    if let used = payload.contextInputTokens, let size = payload.contextWindowSize {
      contextDetail = String(localized: "\(grouped(used)) / \(grouped(size)) 토큰")
    } else if let percent = payload.contextUsedPercent {
      contextDetail = "\(Int(percent.rounded()))%"
    }
    if contextFraction != nil || contextDetail != nil {
      metrics.append(UsageMetric(
        id: "context",
        title: String(localized: "컨텍스트"),
        usedFraction: contextFraction,
        used: payload.contextInputTokens,
        limit: payload.contextWindowSize,
        unit: "tokens",
        detail: contextDetail,
        isPrimary: false
      ))
    }

    if let model = payload.modelDisplayName, !model.isEmpty {
      let detail = payload.sessionName.map { "\(model) · \($0)" } ?? model
      metrics.append(UsageMetric(id: "model", title: String(localized: "모델"), detail: detail))
    }
    if let cost = payload.totalCostUSD {
      metrics.append(UsageMetric(
        id: "session-cost",
        title: String(localized: "세션 비용(추정)"),
        detail: usd(cost, fractionDigits: cost < 1 ? 4 : 2)
      ))
    }
    if payload.contextInputTokens != nil || payload.contextOutputTokens != nil {
      var parts: [String] = []
      if let input = payload.contextInputTokens {
        parts.append(String(localized: "입력 \(grouped(input))"))
      }
      if let output = payload.contextOutputTokens {
        parts.append(String(localized: "출력 \(grouped(output))"))
      }
      metrics.append(UsageMetric(id: "session-tokens", title: String(localized: "세션 토큰"), detail: parts.joined(separator: " · ")))
    }

    if !metrics.isEmpty, !metrics.contains(where: \.isPrimary) {
      if let index = metrics.firstIndex(where: { $0.usedFraction != nil }) {
        metrics[index].isPrimary = true
      } else {
        metrics[0].isPrimary = true
      }
    }
    return metrics
  }

  private static func grouped(_ value: Double) -> String {
    let formatter = NumberFormatter()
    formatter.numberStyle = .decimal
    formatter.locale = Locale(identifier: "ko_KR")
    formatter.maximumFractionDigits = 0
    return formatter.string(from: NSNumber(value: value)) ?? String(Int(value.rounded()))
  }

  private static func usd(_ value: Double, fractionDigits: Int = 2) -> String {
    String(format: "$%.\(fractionDigits)f", value)
  }
}

public enum ClaudeStatusLineError {
  public static let noDataMessage = String(localized: "Claude Code statusLine 데이터가 없습니다. 계정 편집에서 statusLine 훅을 설정하고 Claude Code를 한 번 이상 사용하세요.")
}

/// Claude Code statusLine 로컬 캐시만 읽는 Claude Provider.
/// OAuth 자격 증명, ~/.claude 인증 파일, macOS Keychain, 외부 API를 전혀 사용하지 않는다.
public final class ClaudeStatusLineProvider: UsageProvider, AccountAutoImporting, @unchecked Sendable {
  public static let providerID: ProviderID = "claude"
  private let environment: ClaudeStatusLineEnvironment
  public let descriptor: ProviderDescriptor

  public init(environment: ClaudeStatusLineEnvironment = .live()) {
    self.environment = environment
    self.descriptor = ProviderDescriptor(
      id: Self.providerID,
      displayName: "Claude",
      summary: String(localized: "Claude Code statusLine 로컬 캐시의 세션 컨텍스트·모델·비용 (외부 호출 없음)"),
      icon: .symbol("asterisk"),
      tint: RGBAColor(hex: 0xD97757),
      credentialFields: [
        CredentialFieldSpec(
          id: "configDir",
          title: String(localized: "Claude 설정 디렉터리"),
          kind: .filePath,
          isRequired: false,
          placeholder: String(localized: "예: ~/.claude 또는 ~/claude-personal"),
          help: String(localized: "비워 두면 기본 ~/.claude 프로필을 사용합니다. zsh 별칭에 정의된 CLAUDE_CONFIG_DIR 경로를 넣으세요."),
          defaultValue: ClaudeProfilePaths.defaultConfigDir(homeDirectory: environment.homeDirectory)
        ),
      ],
      documentationURL: URL(string: "https://code.claude.com/docs/en/statusline")
    )
  }

  public func fetchUsage(
    for account: ProviderAccount,
    credentials: AccountCredentials,
    context: ProviderContext
  ) async throws -> UsageFetchResult {
    let rawConfigDir = descriptor.resolvedOption("configDir", in: account)
    let configDir = ClaudeProfilePaths.standardizeConfigDir(
      rawConfigDir,
      homeDirectory: environment.homeDirectory
    )
    let profileDirectory = ClaudeProfilePaths.cacheDirectory(
      base: environment.cacheDirectory,
      configDir: configDir,
      homeDirectory: environment.homeDirectory
    )
    var directories = [profileDirectory]
    if ClaudeProfilePaths.isDefaultConfigDir(configDir, homeDirectory: environment.homeDirectory) {
      // 기본 프로필은 프로필별 캐시가 생기기 전의 레거시 루트 캐시도 함께 읽는다.
      directories.append(environment.cacheDirectory)
    }

    var candidates: [(path: String, modified: Date)] = []
    for directory in directories {
      guard let files = try? environment.listFiles(directory) else { continue }
      for name in files where name.hasSuffix(".json") && !name.hasPrefix(".") {
        let path = directory + "/" + name
        candidates.append((path, environment.modificationDate(path) ?? .distantPast))
      }
    }
    guard let newest = candidates.max(by: { $0.modified < $1.modified }) else {
      throw UsageProviderError.configuration(ClaudeStatusLineError.noDataMessage)
    }
    let data: Data
    do {
      data = try environment.readFile(newest.path)
    } catch {
      throw UsageProviderError.configuration(String(localized: "Claude Code statusLine 캐시를 읽지 못했습니다."))
    }
    guard let payload = ClaudeStatusLineParser.parse(data: data) else {
      throw UsageProviderError.decoding(String(localized: "Claude Code statusLine JSON을 해석하지 못했습니다."))
    }
    let metrics = ClaudeStatusLineMetrics.metrics(from: payload)
    guard !metrics.isEmpty else {
      throw UsageProviderError.decoding(String(localized: "Claude Code statusLine 데이터에 표시할 값이 없습니다."))
    }
    return UsageFetchResult(metrics: metrics, planName: payload.modelDisplayName)
  }

  public var autoImportSources: [AutoImportSource] {
    [
      AutoImportSource(
        id: "claude-statusline-setup",
        title: String(localized: "Claude Code statusLine 훅 설정"),
        detail: String(localized: "zsh 별칭의 CLAUDE_CONFIG_DIR로 정의한 프로필을 모두 찾아 각 설정에 훅을 설치하고 프로필별 계정을 가져옵니다. 외부 호출·자격 증명 접근 없이 로컬 캐시로 수집하며 기존 statusLine 명령은 그대로 실행되도록 연결합니다.")
      ),
    ]
  }

  /// 단일 가져오기는 기본 프로필 기준으로 동작한다.
  public func importAccount(from sourceID: String, context: ProviderContext) async throws -> ImportedAccount {
    guard sourceID == "claude-statusline-setup" else {
      throw UsageProviderError.configuration(String(localized: "지원하지 않는 가져오기 원본입니다: \(sourceID)"))
    }
    try installStatusLineHook()
    return ImportedAccount(
      suggestedLabel: String(localized: "Claude Code (로컬)"),
      options: [:],
      credentials: AccountCredentials()
    )
  }

  /// zsh 설정에서 찾은 모든 프로필의 훅을 설치하고, 아직 등록되지 않은 프로필마다 계정을 만든다.
  public func importAccounts(
    from sourceID: String,
    context: ProviderContext,
    existingAccounts: [ProviderAccount]
  ) async throws -> [ImportedAccount] {
    guard sourceID == "claude-statusline-setup" else {
      throw UsageProviderError.configuration(String(localized: "지원하지 않는 가져오기 원본입니다: \(sourceID)"))
    }
    let profiles = try installStatusLineHooks()
    let existingConfigDirs = Set(
      existingAccounts
        .filter { $0.providerID == Self.providerID }
        .map { account in
          ClaudeProfilePaths.standardizeConfigDir(
            account.options["configDir"] ?? "",
            homeDirectory: environment.homeDirectory
          )
        }
    )
    return profiles
      .filter { !existingConfigDirs.contains($0.configDir) }
      .map { profile in
        ImportedAccount(
          suggestedLabel: "Claude Code (\(profile.name))",
          options: ["configDir": profile.configDir],
          credentials: AccountCredentials()
        )
      }
  }

  /// 기본 프로필용 편의 메서드.
  public func installStatusLineHook() throws {
    let profile = ClaudeProfile(
      name: ClaudeProfileDiscovery.defaultProfileName,
      configDir: ClaudeProfilePaths.defaultConfigDir(homeDirectory: environment.homeDirectory)
    )
    try applyStatusLineHooks(profiles: [profile])
  }

  /// Claude Code의 statusLine 설정을 발견한 모든 프로필에 기록하고 헬퍼 바이너리를 안정된 경로에 설치한다.
  /// 기존 설정은 백업하고, 다른 statusLine 명령이 이미 있으면 프로필별 delegate 파일에 보존해
  /// 헬퍼가 같은 입력으로 대신 실행하고 그 출력을 그대로 돌려주게 한다.
  @discardableResult
  public func installStatusLineHooks() throws -> [ClaudeProfile] {
    let env = environment
    let profiles = try ClaudeProfileDiscovery.discover(
      homeDirectory: env.homeDirectory,
      shellConfigPaths: env.shellConfigPaths,
      readFile: { path in
        guard env.fileExists(path) else { return nil }
        let data: Data
        do {
          data = try env.readFile(path)
        } catch {
          throw UsageProviderError.configuration(String(localized: "Claude 셸 설정 파일 \(path)을 읽지 못해 아무 파일도 수정하지 않았습니다."))
        }
        guard let text = String(data: data, encoding: .utf8) else {
          throw UsageProviderError.configuration(String(localized: "Claude 셸 설정 파일 \(path)의 UTF-8 디코딩에 실패해 아무 파일도 수정하지 않았습니다."))
        }
        return text
      }
    )
    try applyStatusLineHooks(profiles: profiles)
    return profiles
  }

  private struct StatusLineHookPlan {
    var settingsPath: String
    var delegatePath: String
    var settingsExisted: Bool
    var originalData: Data?
    var delegateExisted: Bool
    var originalDelegateData: Data?
    var newData: Data
    var delegateCommand: String?
    var removesDelegate: Bool
  }

  private func applyStatusLineHooks(profiles: [ClaudeProfile]) throws {
    guard let helperSource = environment.bundledHelperPath, environment.fileExists(helperSource) else {
      throw UsageProviderError.configuration(String(localized: "번들에 usager-statusline 헬퍼가 없습니다. 앱을 다시 빌드하세요."))
    }
    let command = shellQuoted(environment.helperInstallPath)

    // 모든 프로필의 설정을 먼저 계산·검증한다. 하나라도 실패하면 어떤 파일도 수정하지 않는다.
    var plans: [StatusLineHookPlan] = []
    for profile in profiles {
      let settingsPath = ClaudeProfilePaths.settingsFilePath(configDir: profile.configDir)
      let delegatePath = ClaudeProfilePaths.delegateFilePath(
        helperInstallPath: environment.helperInstallPath,
        configDir: profile.configDir,
        homeDirectory: environment.homeDirectory
      )
      let settingsExisted = environment.fileExists(settingsPath)
      let originalData: Data? = settingsExisted ? try environment.readFile(settingsPath) : nil
      let delegateExisted = environment.fileExists(delegatePath)
      var originalDelegateData: Data?
      if delegateExisted {
        do {
          originalDelegateData = try environment.readFile(delegatePath)
        } catch {
          throw UsageProviderError.configuration(String(localized: "기존 \(delegatePath)을 읽지 못해 수정하지 않았습니다."))
        }
      }
      var settings: [String: Any] = [:]
      if let originalData, !originalData.isEmpty {
        guard let parsed = try? JSONSerialization.jsonObject(with: originalData) as? [String: Any] else {
          throw UsageProviderError.configuration(String(localized: "기존 \(settingsPath)을 해석하지 못해 수정하지 않았습니다."))
        }
        settings = parsed
      }

      var delegateCommand: String?
      var removesDelegate = false
      if let existing = settings["statusLine"] {
        guard let existingDictionary = existing as? [String: Any],
              let existingCommand = existingDictionary["command"] as? String,
              !existingCommand.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty else {
          throw UsageProviderError.configuration(
            String(localized: "기존 statusLine 형식을 해석하지 못해 수정하지 않았습니다. \(settingsPath)의 statusLine을 확인하세요.")
          )
        }
        var updated = existingDictionary
        updated["type"] = "command"
        updated["command"] = command
        if !existingCommand.contains("usager-statusline") {
          // 기존 사용자 statusLine 명령을 보존해 헬퍼가 함께 실행한다.
          delegateCommand = existingCommand
        }
        settings["statusLine"] = updated
      } else {
        removesDelegate = environment.fileExists(delegatePath)
        settings["statusLine"] = [
          "type": "command",
          "command": command,
        ]
      }

      guard JSONSerialization.isValidJSONObject(settings) else {
        throw UsageProviderError.configuration(String(localized: "statusLine 설정을 직렬화하지 못했습니다."))
      }
      let newData: Data
      do {
        newData = try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys])
      } catch {
        throw UsageProviderError.configuration(String(localized: "statusLine 설정을 직렬화하지 못했습니다."))
      }
      plans.append(StatusLineHookPlan(
        settingsPath: settingsPath,
        delegatePath: delegatePath,
        settingsExisted: settingsExisted,
        originalData: originalData,
        delegateExisted: delegateExisted,
        originalDelegateData: originalDelegateData,
        newData: newData,
        delegateCommand: delegateCommand,
        removesDelegate: removesDelegate
      ))
    }

    try environment.copyFile(helperSource, environment.helperInstallPath)
    do {
      for plan in plans {
        if let delegateCommand = plan.delegateCommand {
          try environment.writeFile(plan.delegatePath, Data(delegateCommand.utf8))
        } else if plan.removesDelegate {
          environment.deleteFile(plan.delegatePath)
        }
        if let originalData = plan.originalData, !originalData.isEmpty {
          try? environment.writeFile(plan.settingsPath + ".usager-backup", originalData)
        }
        try environment.writeFile(plan.settingsPath, plan.newData)
      }
    } catch {
      // 쓰기 도중 실패하면 계획 시점 스냅샷으로 settings/delegate를 모두 되돌린다.
      for plan in plans {
        restore(plan)
      }
      throw error
    }
  }

  /// 계획을 만들 때 기록한 기존 settings/delegate 내용으로 파일을 되돌린다. 없던 파일은 삭제한다.
  private func restore(_ plan: StatusLineHookPlan) {
    if plan.settingsExisted {
      if let originalData = plan.originalData {
        try? environment.writeFile(plan.settingsPath, originalData)
      }
    } else {
      environment.deleteFile(plan.settingsPath)
    }
    if plan.delegateExisted {
      if let originalDelegateData = plan.originalDelegateData {
        try? environment.writeFile(plan.delegatePath, originalDelegateData)
      }
    } else {
      environment.deleteFile(plan.delegatePath)
    }
  }

  private func shellQuoted(_ path: String) -> String {
    "'" + path.replacingOccurrences(of: "'", with: "'\\''") + "'"
  }
}
