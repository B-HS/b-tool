import Foundation
import UsageCore
import UsageProviders
import UsagePanel

private func claudeFixtureObject() -> [String: Any] {
  [
    "session_id": "abc123",
    "session_name": "usager 작업",
    "model": ["id": "claude-opus-5-5", "display_name": "Opus"],
    "context_window": [
      "total_input_tokens": 15500,
      "total_output_tokens": 1200,
      "context_window_size": 200000,
      "used_percentage": 8,
      "remaining_percentage": 92,
    ],
    "cost": ["total_cost_usd": 0.01234],
    "rate_limits": [
      "five_hour": ["used_percentage": 23.5, "resets_at": 1_738_425_600],
      "seven_day": ["used_percentage": 41.2, "resets_at": 1_738_857_600],
    ],
  ]
}

private func makeClaudeEnvironment(
  _ root: URL,
  helperSource: URL? = nil,
  shellConfigPaths: [String] = []
) -> ClaudeStatusLineEnvironment {
  ClaudeStatusLineEnvironment(
    cacheDirectory: root.appendingPathComponent("cache").path,
    helperInstallPath: root.appendingPathComponent("app-support/bin/usager-statusline").path,
    bundledHelperPath: helperSource?.path,
    homeDirectory: root.path,
    shellConfigPaths: shellConfigPaths
  )
}

private func defaultSettingsPath(_ root: URL) -> String {
  ClaudeProfilePaths.settingsFilePath(
    configDir: ClaudeProfilePaths.defaultConfigDir(homeDirectory: root.path)
  )
}

private func defaultDelegatePath(_ root: URL) -> String {
  ClaudeProfilePaths.delegateFilePath(
    helperInstallPath: root.appendingPathComponent("app-support/bin/usager-statusline").path,
    configDir: ClaudeProfilePaths.defaultConfigDir(homeDirectory: root.path),
    homeDirectory: root.path
  )
}

private func helperSourceFile(_ root: URL) throws -> URL {
  let helperSource = root.appendingPathComponent("bundle/usager-statusline")
  try FileManager.default.createDirectory(at: helperSource.deletingLastPathComponent(), withIntermediateDirectories: true)
  try Data("#!/bin/sh\n".utf8).write(to: helperSource)
  return helperSource
}

func runClaudeStatusLineTests() async {
  suite("ClaudeStatusLineParser/Metrics")

  await test("공식 statusLine payload에서 컨텍스트·모델·비용·rate_limits를 표시 지표로 바꾼다") {
    let payload = ClaudeStatusLineParser.parse(data: jsonData(claudeFixtureObject()))
    try expect(payload != nil)
    let value = payload!
    try expectEqual(value.sessionID, "abc123")
    try expectEqual(value.modelDisplayName, "Opus")
    try expectEqual(value.contextInputTokens, 15500)
    try expectEqual(value.contextWindowSize, 200000)
    try expectClose(value.totalCostUSD ?? -1, 0.01234)

    let metrics = ClaudeStatusLineMetrics.metrics(from: value)
    try expectEqual(metrics.count, 6)
    try expectEqual(metrics[0].id, "rate-five-hour")
    try expectEqual(metrics[0].title, "세션 (5시간)")
    try expect(metrics[0].isPrimary)
    try expectClose(metrics[0].usedFraction ?? -1, 0.235)
    try expectEqual(metrics[0].resetsAt?.timeIntervalSince1970, 1_738_425_600)
    try expectEqual(metrics[1].id, "rate-seven-day")
    try expect(!metrics[1].isPrimary)
    try expectClose(metrics[1].usedFraction ?? -1, 0.412)
    try expectEqual(metrics[2].id, "context")
    try expect(!metrics[2].isPrimary)
    try expectClose(metrics[2].usedFraction ?? -1, 0.0775)
    try expectEqual(metrics[2].detail ?? "", "15,500 / 200,000 토큰")
    try expectEqual(metrics[3].id, "model")
    try expectEqual(metrics[3].detail ?? "", "Opus · usager 작업")
    try expectEqual(metrics[4].id, "session-cost")
    try expectEqual(metrics[4].detail ?? "", "$0.0123")
    try expectEqual(metrics[5].id, "session-tokens")
    try expectEqual(metrics[5].detail ?? "", "입력 15,500 · 출력 1,200")
  }

  await test("Claude 타일은 컨텍스트 대신 5시간·주간 한도를 표시한다") {
    let payload = ClaudeStatusLineParser.parse(data: jsonData(claudeFixtureObject()))!
    let metrics = ClaudeStatusLineMetrics.metrics(from: payload)
    let account = ProviderAccount(providerID: "claude", label: "Claude")
    let snapshot = UsageSnapshot(
      accountID: account.id,
      providerID: account.providerID,
      fetchedAt: Date(timeIntervalSince1970: 0),
      metrics: metrics
    )
    let usage = AccountUsage(accountID: account.id, providerID: account.providerID, snapshot: snapshot)
    let card = AccountCardModel(account: account, provider: nil, usage: usage, isLoading: false)
    try expectEqual(card.primaryMetric?.id, "rate-five-hour")
    try expectEqual(card.secondaryMetric?.id, "rate-seven-day")
    try expectEqual(card.secondaryMetric?.title, "주간")
  }

  await test("Ultra Claude는 5시간 한도 없이 주간만 표시한다") {
    let object: [String: Any] = [
      "session_id": "ultra",
      "model": ["display_name": "Opus"],
      "context_window": ["used_percentage": 12],
      "rate_limits": [
        "seven_day": ["used_percentage": 55.0, "resets_at": 1_738_857_600],
      ],
    ]
    let payload = ClaudeStatusLineParser.parse(object: object)
    let metrics = ClaudeStatusLineMetrics.metrics(from: payload)
    try expect(metrics.contains(where: { $0.id == "rate-five-hour" }) == false)
    try expectEqual(metrics.first(where: { $0.isPrimary })?.id, "rate-seven-day")
    try expectEqual(metrics.filter(\.isPrimary).count, 1)
    try expect(metrics.contains(where: { $0.id == "context" }))
    let account = ProviderAccount(providerID: "claude", label: "Claude Ultra")
    let snapshot = UsageSnapshot(
      accountID: account.id,
      providerID: account.providerID,
      fetchedAt: Date(timeIntervalSince1970: 0),
      metrics: metrics
    )
    let usage = AccountUsage(accountID: account.id, providerID: account.providerID, snapshot: snapshot)
    let card = AccountCardModel(account: account, provider: nil, usage: usage, isLoading: false)
    try expectEqual(card.primaryMetric?.id, "rate-seven-day")
    try expect(card.secondaryMetric == nil)
  }

  await test("Claude 퍼센트는 소수점 없이 정수로 표시한다") {
    let object: [String: Any] = [
      "context_window": ["used_percentage": 23.5],
      "rate_limits": [
        "five_hour": ["used_percentage": 23.5],
        "seven_day": ["used_percentage": 41.2],
      ],
    ]
    let metrics = ClaudeStatusLineMetrics.metrics(from: ClaudeStatusLineParser.parse(object: object))
    try expectEqual(UsageFormatter.percent(metrics[0].usedFraction), "24%")
    try expectEqual(UsageFormatter.percent(metrics[1].usedFraction), "41%")
    try expectEqual(metrics.first(where: { $0.id == "context" })?.detail, "24%")
  }

  await test("used_percentage null과 누락 필드를 관대하게 처리한다") {
    let object: [String: Any] = [
      "session_id": "s",
      "model": ["display_name": "Sonnet"],
      "context_window": [
        "total_input_tokens": 0,
        "context_window_size": 0,
        "used_percentage": NSNull(),
        "current_usage": NSNull(),
      ],
      "cost": ["total_cost_usd": 0],
    ]
    let payload = ClaudeStatusLineParser.parse(data: jsonData(object))!
    let metrics = ClaudeStatusLineMetrics.metrics(from: payload)
    try expect(metrics.contains(where: { $0.id == "model" }))
    try expect(metrics.contains(where: { $0.id == "session-cost" }))
    try expectEqual(metrics.first(where: { $0.id == "session-cost" })?.detail, "$0.0000")
    try expect(metrics.contains(where: { $0.id == "rate-five-hour" }) == false)
    try expectEqual(metrics.filter(\.isPrimary).count, 1)
  }

  await test("spend_limit 금액과 기간을 표시한다") {
    let object: [String: Any] = [
      "model": ["display_name": "Opus"],
      "context_window": ["used_percentage": 20],
      "rate_limits": [
        "spend_limit": [
          "used_percentage": 62.8,
          "resets_at": 1_740_787_200,
          "used_usd": 314.12,
          "limit_usd": 500,
          "period": "monthly",
        ],
      ],
    ]
    let payload = ClaudeStatusLineParser.parse(object: object)
    let metrics = ClaudeStatusLineMetrics.metrics(from: payload)
    let spend = metrics.first(where: { $0.id == "spend-limit" })
    try expect(spend != nil)
    try expectClose(spend?.usedFraction ?? -1, 0.628)
    try expectEqual(spend?.detail ?? "", "$314.12 / $500.00 (monthly)")
    try expectEqual(spend?.resetsAt?.timeIntervalSince1970, 1_740_787_200)
    let context = metrics.first(where: { $0.id == "context" })
    try expectClose(context?.usedFraction ?? -1, 0.2)
  }

  suite("ClaudeStatusLineProvider")

  await test("가장 최근 수정된 세션 캐시 파일을 읽는다") {
    let root = temporaryDirectory("claude-statusline")
    let env = makeClaudeEnvironment(root)
    let oldObject = claudeFixtureObject()
    let newObject: [String: Any] = [
      "session_id": "new",
      "model": ["display_name": "Sonnet"],
      "context_window": ["total_input_tokens": 1000, "context_window_size": 200000, "used_percentage": 1],
    ]
    try env.writeFile(env.cacheDirectory + "/old.json", jsonData(oldObject))
    try env.writeFile(env.cacheDirectory + "/new.json", jsonData(newObject))
    try env.writeFile(env.cacheDirectory + "/.hidden.json", jsonData(oldObject))
    try env.writeFile(env.cacheDirectory + "/notes.txt", Data("ignore".utf8))
    var stamped = env
    stamped.modificationDate = { path in
      if path.hasSuffix("old.json") { return Date(timeIntervalSince1970: 100) }
      if path.hasSuffix("new.json") { return Date(timeIntervalSince1970: 200) }
      return Date(timeIntervalSince1970: 300)
    }
    let provider = ClaudeStatusLineProvider(environment: stamped)
    let account = ProviderAccount(providerID: "claude", label: "로컬")
    let result = try await provider.fetchUsage(
      for: account,
      credentials: AccountCredentials(),
      context: ProviderContext(http: StubHTTPClient { _ in response(500) }, now: { fixedTestTimestamp() })
    )
    try expectEqual(result.planName, "Sonnet")
    try expectEqual(result.metrics.first?.id, "context")
    try expectClose(result.metrics.first?.usedFraction ?? -1, 1000.0 / 200000.0)
  }

  await test("캐시가 없으면 외부 호출 없이 configuration 오류를 낸다") {
    let root = temporaryDirectory("claude-statusline-empty")
    let env = makeClaudeEnvironment(root)
    let provider = ClaudeStatusLineProvider(environment: env)
    let account = ProviderAccount(providerID: "claude", label: "로컬")
    do {
      _ = try await provider.fetchUsage(
        for: account,
        credentials: AccountCredentials(),
        context: ProviderContext(http: StubHTTPClient { _ in response(500) }, now: { fixedTestTimestamp() })
      )
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .configuration(let message) = error else {
        throw ExpectationFailure(description: "configuration 오류가 아닙니다: \(error)")
      }
      try expect(message.contains("statusLine"))
    }
  }

  await test("잘못된 캐시 JSON은 decoding 오류를 낸다") {
    let root = temporaryDirectory("claude-statusline-bad")
    let env = makeClaudeEnvironment(root)
    try env.writeFile(env.cacheDirectory + "/broken.json", Data("not json".utf8))
    let provider = ClaudeStatusLineProvider(environment: env)
    let account = ProviderAccount(providerID: "claude", label: "로컬")
    do {
      _ = try await provider.fetchUsage(
        for: account,
        credentials: AccountCredentials(),
        context: ProviderContext(http: StubHTTPClient { _ in response(500) }, now: { fixedTestTimestamp() })
      )
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .decoding = error else {
        throw ExpectationFailure(description: "decoding 오류가 아닙니다: \(error)")
      }
    }
  }

  await test("descriptor에는 비밀 자격 증명 없이 configDir 옵션 필드만 있고 statusLine 안내 문서를 가리킨다") {
    let root = temporaryDirectory("claude-desc")
    let provider = ClaudeStatusLineProvider(environment: makeClaudeEnvironment(root))
    try expect(provider.descriptor.credentialFields.allSatisfy { !$0.isSecret })
    let configDirField = provider.descriptor.field(id: "configDir")
    try expect(configDirField != nil)
    try expectEqual(configDirField?.isRequired, false)
    if case .some(.filePath) = configDirField?.kind {} else {
      throw ExpectationFailure(description: "configDir는 filePath 필드여야 합니다")
    }
    try expectEqual(configDirField?.defaultValue, ClaudeProfilePaths.defaultConfigDir(homeDirectory: root.path))
    try expect(provider.descriptor.summary.contains("statusLine"))
    try expect(provider.descriptor.documentationURL?.absoluteString.contains("statusline") == true)
    try expectEqual(provider.autoImportSources.first?.id, "claude-statusline-setup")
  }

  suite("Claude statusLine 훅 설치")

  await test("settings.json이 없으면 새로 만들고 헬퍼를 설치한다") {
    let root = temporaryDirectory("claude-hook-new")
    let helperSource = root.appendingPathComponent("bundle/usager-statusline")
    try FileManager.default.createDirectory(at: helperSource.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("#!/bin/sh\n".utf8).write(to: helperSource)
    let env = makeClaudeEnvironment(root, helperSource: helperSource)
    let provider = ClaudeStatusLineProvider(environment: env)
    let http = StubHTTPClient { _ in response(500) }
    let imported = try await provider.importAccount(
      from: "claude-statusline-setup",
      context: ProviderContext(http: http, now: { fixedTestTimestamp() })
    )
    try expectEqual(imported.suggestedLabel, "Claude Code (로컬)")
    try expect(imported.credentials.isEmpty)
    try expect(FileManager.default.isExecutableFile(atPath: env.helperInstallPath))

    let settingsData = try Data(contentsOf: URL(fileURLWithPath: defaultSettingsPath(root)))
    let settings = try JSONSerialization.jsonObject(with: settingsData) as? [String: Any]
    let statusLine = settings?["statusLine"] as? [String: Any]
    try expectEqual(statusLine?["type"] as? String, "command")
    let command = statusLine?["command"] as? String ?? ""
    try expect(command.contains("usager-statusline"))
    try expect(command.hasPrefix("'"))
    try expect(!FileManager.default.fileExists(atPath: defaultSettingsPath(root) + ".usager-backup"))
    try expect(!FileManager.default.fileExists(atPath: defaultDelegatePath(root)))
  }

  await test("기존 설정 키를 보존하고 백업을 남긴다") {
    let root = temporaryDirectory("claude-hook-existing")
    let helperSource = root.appendingPathComponent("bundle/usager-statusline")
    try FileManager.default.createDirectory(at: helperSource.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("#!/bin/sh\n".utf8).write(to: helperSource)
    let env = makeClaudeEnvironment(root, helperSource: helperSource)
    let original = jsonData(["theme": "dark", "permissions": ["allow": ["Bash(ls)"]]])
    try env.writeFile(defaultSettingsPath(root), original)
    let provider = ClaudeStatusLineProvider(environment: env)
    _ = try await provider.importAccount(
      from: "claude-statusline-setup",
      context: ProviderContext(http: StubHTTPClient { _ in response(500) }, now: { fixedTestTimestamp() })
    )
    let settings = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: defaultSettingsPath(root)))) as? [String: Any]
    try expectEqual(settings?["theme"] as? String, "dark")
    try expect(settings?["permissions"] != nil)
    try expect(settings?["statusLine"] != nil)
    let backup = try Data(contentsOf: URL(fileURLWithPath: defaultSettingsPath(root) + ".usager-backup"))
    try expectEqual(backup, original)
  }

  await test("우리 statusLine이 이미 있으면 명령만 갱신하고 padding을 유지한다") {
    let root = temporaryDirectory("claude-hook-ours")
    let helperSource = root.appendingPathComponent("bundle/usager-statusline")
    try FileManager.default.createDirectory(at: helperSource.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("#!/bin/sh\n".utf8).write(to: helperSource)
    let env = makeClaudeEnvironment(root, helperSource: helperSource)
    let existing: [String: Any] = [
      "statusLine": [
        "type": "command",
        "command": "'/old/location/usager-statusline'",
        "padding": 2,
      ],
    ]
    try env.writeFile(defaultSettingsPath(root), jsonData(existing))
    let provider = ClaudeStatusLineProvider(environment: env)
    try provider.installStatusLineHook()
    let settings = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: defaultSettingsPath(root)))) as? [String: Any]
    let statusLine = settings?["statusLine"] as? [String: Any]
    try expectEqual(statusLine?["padding"] as? Int, 2)
    let command = statusLine?["command"] as? String ?? ""
    try expect(command.contains(env.helperInstallPath))
  }

  await test("다른 statusLine 명령은 보존하고 헬퍼가 대신 실행하도록 연결한다") {
    let root = temporaryDirectory("claude-hook-other")
    let helperSource = root.appendingPathComponent("bundle/usager-statusline")
    try FileManager.default.createDirectory(at: helperSource.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("#!/bin/sh\n".utf8).write(to: helperSource)
    let env = makeClaudeEnvironment(root, helperSource: helperSource)
    let legacyCommand = "bash ~/.claude/statusline-command.sh"
    let original = jsonData([
      "theme": "dark",
      "statusLine": ["type": "command", "command": legacyCommand, "padding": 2],
    ])
    try env.writeFile(defaultSettingsPath(root), original)
    let provider = ClaudeStatusLineProvider(environment: env)
    try provider.installStatusLineHook()

    let settings = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: defaultSettingsPath(root)))) as? [String: Any]
    let statusLine = settings?["statusLine"] as? [String: Any]
    try expectEqual(statusLine?["type"] as? String, "command")
    try expectEqual(statusLine?["padding"] as? Int, 2)
    let command = statusLine?["command"] as? String ?? ""
    try expect(command.contains(env.helperInstallPath))
    try expect(!command.contains("statusline-command.sh"))
    let delegate = try String(contentsOfFile: defaultDelegatePath(root), encoding: .utf8)
    try expectEqual(delegate, legacyCommand)
    let backup = try Data(contentsOf: URL(fileURLWithPath: defaultSettingsPath(root) + ".usager-backup"))
    try expectEqual(backup, original)
    try expectEqual(settings?["theme"] as? String, "dark")
  }

  await test("깨진 settings.json은 수정하지 않는다") {
    let root = temporaryDirectory("claude-hook-broken")
    let helperSource = root.appendingPathComponent("bundle/usager-statusline")
    try FileManager.default.createDirectory(at: helperSource.deletingLastPathComponent(), withIntermediateDirectories: true)
    try Data("#!/bin/sh\n".utf8).write(to: helperSource)
    let env = makeClaudeEnvironment(root, helperSource: helperSource)
    let original = Data("not json".utf8)
    try env.writeFile(defaultSettingsPath(root), original)
    let provider = ClaudeStatusLineProvider(environment: env)
    do {
      try provider.installStatusLineHook()
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .configuration(let message) = error else {
        throw ExpectationFailure(description: "configuration 오류가 아닙니다: \(error)")
      }
      try expect(message.contains("해석하지 못해"))
    }
    let unchanged = try Data(contentsOf: URL(fileURLWithPath: defaultSettingsPath(root)))
    try expectEqual(unchanged, original)
  }

  suite("ClaudeProfilePaths")

  await test("기본 configDir와 경로 확장·표준화를 계산한다") {
    let home = "/Users/tester"
    try expectEqual(ClaudeProfilePaths.defaultConfigDir(homeDirectory: home), "/Users/tester/.claude")
    try expectEqual(ClaudeProfilePaths.standardizeConfigDir("", homeDirectory: home), "/Users/tester/.claude")
    try expectEqual(ClaudeProfilePaths.standardizeConfigDir("   ", homeDirectory: home), "/Users/tester/.claude")
    try expectEqual(ClaudeProfilePaths.standardizeConfigDir("~/claude-personal", homeDirectory: home), "/Users/tester/claude-personal")
    try expectEqual(ClaudeProfilePaths.standardizeConfigDir("$HOME/claude-work", homeDirectory: home), "/Users/tester/claude-work")
    try expectEqual(ClaudeProfilePaths.standardizeConfigDir("${HOME}/claude-ultra", homeDirectory: home), "/Users/tester/claude-ultra")
    try expectEqual(ClaudeProfilePaths.standardizeConfigDir("~/claude-personal/", homeDirectory: home), "/Users/tester/claude-personal")
    try expectEqual(ClaudeProfilePaths.standardizeConfigDir("/Users/tester//claude-personal/./", homeDirectory: home), "/Users/tester/claude-personal")
    try expectEqual(ClaudeProfilePaths.standardizeConfigDir("~", homeDirectory: home), "/Users/tester")
    try expect(ClaudeProfilePaths.isDefaultConfigDir("~/.claude", homeDirectory: home))
    try expect(!ClaudeProfilePaths.isDefaultConfigDir("~/claude-personal", homeDirectory: home))
  }

  await test("캐시 키와 프로필별 경로를 계산한다") {
    try expectEqual(
      ClaudeProfilePaths.cacheKey(forConfigDir: "/Users/tester/.claude"),
      "Users-tester-.claude-a4461adc7d2fd2df"
    )
    try expectEqual(
      ClaudeProfilePaths.cacheKey(forConfigDir: "/Users/tester/claude personal"),
      "Users-tester-claude-personal-49b3fecbaab52751"
    )
    try expectEqual(ClaudeProfilePaths.cacheKey(forConfigDir: ""), "profile-cbf29ce484222325")
    try expectEqual(ClaudeProfilePaths.cacheKey(forConfigDir: "/"), "profile-af63a24c860189fe")
    try expectEqual(
      ClaudeProfilePaths.cacheKey(forConfigDir: "/" + String(repeating: "a", count: 60)),
      String(repeating: "a", count: 48) + "-de94b02f31733942"
    )
    let home = "/Users/tester"
    try expectEqual(
      ClaudeProfilePaths.cacheDirectory(base: "/tmp/Usager/cache", configDir: "~/.claude", homeDirectory: home),
      "/tmp/Usager/cache/profiles/Users-tester-.claude-a4461adc7d2fd2df"
    )
    try expectEqual(
      ClaudeProfilePaths.settingsFilePath(configDir: "/Users/tester/.claude"),
      "/Users/tester/.claude/settings.json"
    )
    try expectEqual(
      ClaudeProfilePaths.delegateFilePath(
        helperInstallPath: "/tmp/bin/usager-statusline",
        configDir: "~/claude-personal",
        homeDirectory: home
      ),
      "/tmp/bin/usager-statusline.delegate.Users-tester-claude-personal-b3d8a7de70e0e67a"
    )
    try expectEqual(
      ClaudeProfilePaths.legacyDelegateFilePath(helperInstallPath: "/tmp/bin/usager-statusline"),
      "/tmp/bin/usager-statusline.delegate"
    )
  }

  await test("문자 치환만으로 같아지던 configDir 캐시 키가 충돌하지 않는다") {
    let personalSpace = ClaudeProfilePaths.cacheKey(forConfigDir: "/Users/tester/claude personal")
    let personalDash = ClaudeProfilePaths.cacheKey(forConfigDir: "/Users/tester/claude-personal")
    try expect(personalSpace != personalDash)
    try expect(personalSpace.hasPrefix("Users-tester-claude-personal-"))
    try expect(personalDash.hasPrefix("Users-tester-claude-personal-"))
    let rootKey = ClaudeProfilePaths.cacheKey(forConfigDir: "/")
    let defaultDirKey = ClaudeProfilePaths.cacheKey(forConfigDir: "/default")
    try expect(rootKey != defaultDirKey)
    let spaceCache = ClaudeProfilePaths.cacheDirectory(
      base: "/tmp/cache",
      configDir: "~/claude personal",
      homeDirectory: "/Users/tester"
    )
    let dashCache = ClaudeProfilePaths.cacheDirectory(
      base: "/tmp/cache",
      configDir: "~/claude-personal",
      homeDirectory: "/Users/tester"
    )
    try expect(spaceCache != dashCache)
    let rootCache = ClaudeProfilePaths.cacheDirectory(base: "/tmp/cache", configDir: "/", homeDirectory: "/Users/tester")
    let defaultCache = ClaudeProfilePaths.cacheDirectory(base: "/tmp/cache", configDir: "/default", homeDirectory: "/Users/tester")
    try expect(rootCache != defaultCache)
  }

  suite("ClaudeProfileDiscovery")

  await test("zsh 별칭에서 CLAUDE_CONFIG_DIR 프로필만 뽑는다") {
    let text = """
    # alias claude-comment='CLAUDE_CONFIG_DIR="$HOME/claude-comment" claude'
    alias claude-personal='CLAUDE_CONFIG_DIR="$HOME/claude-personal" claude'
    alias claude-work="CLAUDE_CONFIG_DIR='${HOME}/claude-work' claude --dangerously-skip-permissions"
    alias claude-tilde='CLAUDE_CONFIG_DIR=~/claude-tilde claude'
    alias claude-bare='CLAUDE_CONFIG_DIR=$HOME/claude-bare claude'
    alias cld='claude --dangerously-skip-permissions'
    alias ll='ls -la'
    alias claude-node='claude --version'
    export CLAUDE_CONFIG_DIR="$HOME/claude-export"
    """
    let profiles = ClaudeProfileDiscovery.parseAliases(in: text, homeDirectory: "/Users/tester")
    try expectEqual(profiles.map(\.name), ["claude-personal", "claude-work", "claude-tilde", "claude-bare"])
    try expectEqual(profiles.map(\.configDir), [
      "/Users/tester/claude-personal",
      "/Users/tester/claude-work",
      "/Users/tester/claude-tilde",
      "/Users/tester/claude-bare",
    ])
  }

  await test("discover는 기본 프로필을 포함하고 파일 순서로 중복을 제거한다") {
    let home = "/Users/tester"
    let files: [String: String] = [
      "/Users/tester/.zshrc": """
      alias claude-personal='CLAUDE_CONFIG_DIR="$HOME/claude-personal" claude'
      alias claude-default='CLAUDE_CONFIG_DIR="$HOME/.claude" claude'
      """,
      "/Users/tester/.zshenv": """
      alias claude-work='CLAUDE_CONFIG_DIR="~/claude-work" claude'
      alias claude-personal-dup='CLAUDE_CONFIG_DIR="/Users/tester/claude-personal/" claude'
      """,
    ]
    let profiles = try ClaudeProfileDiscovery.discover(
      homeDirectory: home,
      shellConfigPaths: ["/Users/tester/.zshrc", "/Users/tester/.zprofile", "/Users/tester/.zshenv"],
      readFile: { files[$0] }
    )
    try expectEqual(profiles.map(\.name), ["claude", "claude-personal", "claude-work"])
    try expectEqual(profiles.map(\.configDir), [
      "/Users/tester/.claude",
      "/Users/tester/claude-personal",
      "/Users/tester/claude-work",
    ])
  }

  await test("claude 별칭이 CLAUDE_CONFIG_DIR를 정의하면 기본 프로필 경로로 쓴다") {
    let files = [
      "/Users/tester/.zshrc": "alias claude='CLAUDE_CONFIG_DIR=\"$HOME/.claude-work\" claude'",
    ]
    let profiles = try ClaudeProfileDiscovery.discover(
      homeDirectory: "/Users/tester",
      shellConfigPaths: ["/Users/tester/.zshrc"],
      readFile: { files[$0] }
    )
    try expectEqual(profiles.count, 1)
    try expectEqual(profiles[0].name, "claude")
    try expectEqual(profiles[0].configDir, "/Users/tester/.claude-work")
  }

  await test("쉘 설정 경로는 ZDOTDIR의 zsh 파일을 순서대로 포함하고 중복을 제거한다") {
    let paths = ClaudeProfileDiscovery.defaultShellConfigPaths(
      homeDirectory: "/Users/tester",
      environment: ["ZDOTDIR": "$HOME/.config/zsh"]
    )
    try expectEqual(paths, [
      "/Users/tester/.zshenv",
      "/Users/tester/.config/zsh/.zshenv",
      "/Users/tester/.config/zsh/.zprofile",
      "/Users/tester/.config/zsh/.zshrc",
      "/Users/tester/.config/zsh/.zlogin",
    ])
    let homeZdotdir = ClaudeProfileDiscovery.defaultShellConfigPaths(
      homeDirectory: "/Users/tester",
      environment: ["ZDOTDIR": "$HOME"]
    )
    try expectEqual(homeZdotdir, [
      "/Users/tester/.zshenv",
      "/Users/tester/.zprofile",
      "/Users/tester/.zshrc",
      "/Users/tester/.zlogin",
    ])
    let defaultPaths = ClaudeProfileDiscovery.defaultShellConfigPaths(
      homeDirectory: "/Users/tester",
      environment: [:]
    )
    try expectEqual(defaultPaths, ["/Users/tester/.zshrc", "/Users/tester/.zshenv", "/Users/tester/.zprofile"])
  }

  suite("ClaudeStatusLineProvider 프로필 캐시")

  await test("계정 configDir별 프로필 캐시를 읽어 데이터가 섞이지 않는다") {
    let root = temporaryDirectory("claude-profile-cache")
    let env = makeClaudeEnvironment(root)
    let home = root.path
    let defaultDir = ClaudeProfilePaths.defaultConfigDir(homeDirectory: home)
    let personalDir = ClaudeProfilePaths.standardizeConfigDir("~/claude-personal", homeDirectory: home)
    let defaultCache = ClaudeProfilePaths.cacheDirectory(base: env.cacheDirectory, configDir: defaultDir, homeDirectory: home)
    let personalCache = ClaudeProfilePaths.cacheDirectory(base: env.cacheDirectory, configDir: personalDir, homeDirectory: home)
    try env.writeFile(defaultCache + "/default.json", jsonData([
      "session_id": "default",
      "model": ["display_name": "Opus"],
      "context_window": ["total_input_tokens": 2000, "context_window_size": 200000, "used_percentage": 1],
    ]))
    try env.writeFile(personalCache + "/personal.json", jsonData([
      "session_id": "personal",
      "model": ["display_name": "Sonnet"],
      "context_window": ["total_input_tokens": 1000, "context_window_size": 200000, "used_percentage": 1],
    ]))
    try env.writeFile(env.cacheDirectory + "/legacy.json", jsonData([
      "session_id": "legacy",
      "model": ["display_name": "Haiku"],
      "context_window": ["total_input_tokens": 3000, "context_window_size": 200000, "used_percentage": 1],
    ]))
    var stamped = env
    stamped.modificationDate = { path in
      if path.hasSuffix("legacy.json") { return Date(timeIntervalSince1970: 300) }
      if path.hasSuffix("default.json") { return Date(timeIntervalSince1970: 100) }
      if path.hasSuffix("personal.json") { return Date(timeIntervalSince1970: 200) }
      return Date(timeIntervalSince1970: 0)
    }
    let provider = ClaudeStatusLineProvider(environment: stamped)
    let context = ProviderContext(http: StubHTTPClient { _ in response(500) }, now: { fixedTestTimestamp() })
    let personalAccount = ProviderAccount(providerID: "claude", label: "개인", options: ["configDir": "~/claude-personal"])
    let personal = try await provider.fetchUsage(
      for: personalAccount,
      credentials: AccountCredentials(),
      context: context
    )
    try expectEqual(personal.planName, "Sonnet")
    try expectClose(personal.metrics.first?.usedFraction ?? -1, 0.005)

    let defaultAccount = ProviderAccount(providerID: "claude", label: "기본", options: [:])
    let defaultResult = try await provider.fetchUsage(
      for: defaultAccount,
      credentials: AccountCredentials(),
      context: context
    )
    // 기본 프로필은 프로필 캐시와 레거시 루트 중 최신인 레거시 파일을 고른다.
    try expectEqual(defaultResult.planName, "Haiku")

    var profileStamped = env
    profileStamped.modificationDate = { path in
      if path.hasSuffix("legacy.json") { return Date(timeIntervalSince1970: 100) }
      if path.hasSuffix("default.json") { return Date(timeIntervalSince1970: 200) }
      if path.hasSuffix("personal.json") { return Date(timeIntervalSince1970: 300) }
      return Date(timeIntervalSince1970: 0)
    }
    let profileProvider = ClaudeStatusLineProvider(environment: profileStamped)
    let profileDefault = try await profileProvider.fetchUsage(
      for: defaultAccount,
      credentials: AccountCredentials(),
      context: context
    )
    try expectEqual(profileDefault.planName, "Opus")
  }

  await test("다른 프로필 캐시만 있으면 해당 configDir 계정은 데이터 없음으로 실패한다") {
    let root = temporaryDirectory("claude-profile-isolated")
    let env = makeClaudeEnvironment(root)
    let home = root.path
    let defaultCache = ClaudeProfilePaths.cacheDirectory(
      base: env.cacheDirectory,
      configDir: ClaudeProfilePaths.defaultConfigDir(homeDirectory: home),
      homeDirectory: home
    )
    try env.writeFile(defaultCache + "/default.json", jsonData(claudeFixtureObject()))
    let provider = ClaudeStatusLineProvider(environment: env)
    let account = ProviderAccount(providerID: "claude", label: "개인", options: ["configDir": "~/claude-personal"])
    do {
      _ = try await provider.fetchUsage(
        for: account,
        credentials: AccountCredentials(),
        context: ProviderContext(http: StubHTTPClient { _ in response(500) }, now: { fixedTestTimestamp() })
      )
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .configuration(let message) = error else {
        throw ExpectationFailure(description: "configuration 오류가 아닙니다: \(error)")
      }
      try expect(message.contains("statusLine"))
    }
  }

  suite("Claude 멀티 프로필 훅 설치")

  await test("zsh에서 발견한 모든 프로필의 settings.json에 statusLine 훅을 설치한다") {
    let root = temporaryDirectory("claude-hook-profiles")
    let helperSource = try helperSourceFile(root)
    let zshrc = root.appendingPathComponent(".zshrc")
    writeFile(zshrc, Data("""
    alias claude-personal='CLAUDE_CONFIG_DIR="$HOME/claude-personal" claude'
    alias claude-work='CLAUDE_CONFIG_DIR="~/claude-work" claude'
    """.utf8))
    let env = makeClaudeEnvironment(root, helperSource: helperSource, shellConfigPaths: [zshrc.path])
    let home = root.path
    let personalSettingsPath = ClaudeProfilePaths.settingsFilePath(
      configDir: ClaudeProfilePaths.standardizeConfigDir("~/claude-personal", homeDirectory: home)
    )
    let personalOriginal = jsonData([
      "theme": "light",
      "statusLine": ["type": "command", "command": "bash ~/.claude/custom.sh", "padding": 1],
    ])
    try env.writeFile(personalSettingsPath, personalOriginal)
    let provider = ClaudeStatusLineProvider(environment: env)
    let profiles = try provider.installStatusLineHooks()
    try expectEqual(profiles.map(\.name), ["claude", "claude-personal", "claude-work"])
    try expect(FileManager.default.isExecutableFile(atPath: env.helperInstallPath))

    for profile in profiles {
      let settingsPath = ClaudeProfilePaths.settingsFilePath(configDir: profile.configDir)
      let settings = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: settingsPath))) as? [String: Any]
      let statusLine = settings?["statusLine"] as? [String: Any]
      try expectEqual(statusLine?["type"] as? String, "command")
      let command = statusLine?["command"] as? String ?? ""
      try expect(command.contains(env.helperInstallPath))
    }

    let personalSettings = try JSONSerialization.jsonObject(with: Data(contentsOf: URL(fileURLWithPath: personalSettingsPath))) as? [String: Any]
    let personalStatusLine = personalSettings?["statusLine"] as? [String: Any]
    try expectEqual(personalStatusLine?["padding"] as? Int, 1)
    try expectEqual(personalSettings?["theme"] as? String, "light")
    let personalDelegate = ClaudeProfilePaths.delegateFilePath(
      helperInstallPath: env.helperInstallPath,
      configDir: ClaudeProfilePaths.standardizeConfigDir("~/claude-personal", homeDirectory: home),
      homeDirectory: home
    )
    try expectEqual(try String(contentsOfFile: personalDelegate, encoding: .utf8), "bash ~/.claude/custom.sh")
    let backup = try Data(contentsOf: URL(fileURLWithPath: personalSettingsPath + ".usager-backup"))
    try expectEqual(backup, personalOriginal)

    let workDelegate = ClaudeProfilePaths.delegateFilePath(
      helperInstallPath: env.helperInstallPath,
      configDir: ClaudeProfilePaths.standardizeConfigDir("~/claude-work", homeDirectory: home),
      homeDirectory: home
    )
    try expect(!FileManager.default.fileExists(atPath: workDelegate))
    try expect(!FileManager.default.fileExists(atPath: ClaudeProfilePaths.legacyDelegateFilePath(helperInstallPath: env.helperInstallPath)))
  }

  await test("프로필 하나의 settings.json 파싱이 실패하면 어떤 파일도 수정하지 않는다") {
    let root = temporaryDirectory("claude-hook-broken-profile")
    let helperSource = try helperSourceFile(root)
    let zshrc = root.appendingPathComponent(".zshrc")
    writeFile(zshrc, Data("alias claude-personal='CLAUDE_CONFIG_DIR=\"$HOME/claude-personal\" claude'\n".utf8))
    let env = makeClaudeEnvironment(root, helperSource: helperSource, shellConfigPaths: [zshrc.path])
    let defaultPath = defaultSettingsPath(root)
    let defaultOriginal = jsonData(["theme": "dark"])
    try env.writeFile(defaultPath, defaultOriginal)
    let personalPath = ClaudeProfilePaths.settingsFilePath(
      configDir: ClaudeProfilePaths.standardizeConfigDir("~/claude-personal", homeDirectory: root.path)
    )
    let broken = Data("not json".utf8)
    try env.writeFile(personalPath, broken)
    let provider = ClaudeStatusLineProvider(environment: env)
    do {
      _ = try provider.installStatusLineHooks()
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .configuration(let message) = error else {
        throw ExpectationFailure(description: "configuration 오류가 아닙니다: \(error)")
      }
      try expect(message.contains("해석하지 못해"))
    }
    try expectEqual(try Data(contentsOf: URL(fileURLWithPath: defaultPath)), defaultOriginal)
    try expectEqual(try Data(contentsOf: URL(fileURLWithPath: personalPath)), broken)
    try expect(!FileManager.default.fileExists(atPath: env.helperInstallPath))
    try expect(!FileManager.default.fileExists(atPath: defaultPath + ".usager-backup"))
    try expect(!FileManager.default.fileExists(atPath: personalPath + ".usager-backup"))
  }

  await test("훅 적용 중 쓰기가 실패하면 이미 기록한 settings와 delegate를 원래 내용으로 복원한다") {
    let root = temporaryDirectory("claude-hook-rollback")
    let helperSource = try helperSourceFile(root)
    let zshrc = root.appendingPathComponent(".zshrc")
    writeFile(zshrc, Data("alias claude-personal='CLAUDE_CONFIG_DIR=\"$HOME/claude-personal\" claude'\n".utf8))
    let home = root.path
    let defaultPath = defaultSettingsPath(root)
    let defaultOriginal = jsonData([
      "theme": "dark",
      "statusLine": ["type": "command", "command": "bash ~/.claude/old-statusline.sh"],
    ])
    let existingDelegatePath = defaultDelegatePath(root)
    let staleDelegate = Data("bash ~/.claude/stale.sh".utf8)
    let personalConfigDir = ClaudeProfilePaths.standardizeConfigDir("~/claude-personal", homeDirectory: home)
    let personalPath = ClaudeProfilePaths.settingsFilePath(configDir: personalConfigDir)
    let personalDelegatePath = ClaudeProfilePaths.delegateFilePath(
      helperInstallPath: root.appendingPathComponent("app-support/bin/usager-statusline").path,
      configDir: personalConfigDir,
      homeDirectory: home
    )
    var env = makeClaudeEnvironment(root, helperSource: helperSource, shellConfigPaths: [zshrc.path])
    try env.writeFile(defaultPath, defaultOriginal)
    try env.writeFile(existingDelegatePath, staleDelegate)
    // 두 번째 프로필 settings 쓰기에서 한 번만 실패하게 주입한다.
    let failedPersonalWrite = LockedBox(false)
    let originalWriteFile = env.writeFile
    env.writeFile = { path, data in
      if path == personalPath, !failedPersonalWrite.get() {
        failedPersonalWrite.set(true)
        throw NSError(domain: "selftest", code: 7)
      }
      try originalWriteFile(path, data)
    }
    let provider = ClaudeStatusLineProvider(environment: env)
    do {
      _ = try provider.installStatusLineHooks()
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as NSError {
      try expectEqual(error.domain, "selftest")
      try expectEqual(error.code, 7)
    }
    try expect(failedPersonalWrite.get())
    try expectEqual(try Data(contentsOf: URL(fileURLWithPath: defaultPath)), defaultOriginal)
    try expectEqual(try Data(contentsOf: URL(fileURLWithPath: existingDelegatePath)), staleDelegate)
    try expect(!FileManager.default.fileExists(atPath: personalPath))
    try expect(!FileManager.default.fileExists(atPath: personalDelegatePath))
  }

  await test("installStatusLineHook은 zsh에 다른 프로필이 있어도 기본 프로필만 설치한다") {
    let root = temporaryDirectory("claude-hook-default-only")
    let helperSource = try helperSourceFile(root)
    let zshrc = root.appendingPathComponent(".zshrc")
    writeFile(zshrc, Data("alias claude-personal='CLAUDE_CONFIG_DIR=\"$HOME/claude-personal\" claude'\n".utf8))
    let env = makeClaudeEnvironment(root, helperSource: helperSource, shellConfigPaths: [zshrc.path])
    let provider = ClaudeStatusLineProvider(environment: env)
    try provider.installStatusLineHook()
    try expect(FileManager.default.fileExists(atPath: defaultSettingsPath(root)))
    let personalPath = ClaudeProfilePaths.settingsFilePath(
      configDir: ClaudeProfilePaths.standardizeConfigDir("~/claude-personal", homeDirectory: root.path)
    )
    try expect(!FileManager.default.fileExists(atPath: personalPath))
  }

  await test("셸 설정 파일을 읽지 못하면 installStatusLineHooks는 경로가 담긴 configuration 오류를 내고 수정하지 않는다") {
    let root = temporaryDirectory("claude-shell-read-fail")
    let helperSource = try helperSourceFile(root)
    let zshrc = root.appendingPathComponent(".zshrc")
    writeFile(zshrc, Data("alias claude-personal='CLAUDE_CONFIG_DIR=\"$HOME/claude-personal\" claude'\n".utf8))
    let existingSettingsPath = defaultSettingsPath(root)
    let existingSettings = jsonData(["theme": "dark"])
    var env = makeClaudeEnvironment(root, helperSource: helperSource, shellConfigPaths: [zshrc.path])
    try env.writeFile(existingSettingsPath, existingSettings)
    env.readFile = { path in
      if path == zshrc.path {
        throw NSError(domain: "selftest-read", code: 1)
      }
      return try Data(contentsOf: URL(fileURLWithPath: path))
    }
    let provider = ClaudeStatusLineProvider(environment: env)
    do {
      _ = try provider.installStatusLineHooks()
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .configuration(let message) = error else {
        throw ExpectationFailure(description: "configuration 오류가 아닙니다: \(error)")
      }
      try expect(message.contains(zshrc.path))
    }
    try expectEqual(try Data(contentsOf: URL(fileURLWithPath: existingSettingsPath)), existingSettings)
    try expect(!FileManager.default.fileExists(atPath: env.helperInstallPath))
    try expect(!FileManager.default.fileExists(atPath: existingSettingsPath + ".usager-backup"))
  }

  await test("셸 설정 파일 UTF-8 디코딩에 실패하면 importAccounts는 경로가 담긴 configuration 오류를 내고 수정하지 않는다") {
    let root = temporaryDirectory("claude-shell-utf8-fail")
    let helperSource = try helperSourceFile(root)
    let zshrc = root.appendingPathComponent(".zshrc")
    writeFile(zshrc, Data([0xff, 0xfe, 0xfd]))
    let existingSettingsPath = defaultSettingsPath(root)
    let existingSettings = jsonData(["theme": "light"])
    var env = makeClaudeEnvironment(root, helperSource: helperSource, shellConfigPaths: [zshrc.path])
    try env.writeFile(existingSettingsPath, existingSettings)
    env.readFile = { path in
      if path == zshrc.path {
        return Data([0xff, 0xfe, 0xfd])
      }
      return try Data(contentsOf: URL(fileURLWithPath: path))
    }
    let provider = ClaudeStatusLineProvider(environment: env)
    let context = ProviderContext(http: StubHTTPClient { _ in response(500) }, now: { fixedTestTimestamp() })
    do {
      _ = try await provider.importAccounts(
        from: "claude-statusline-setup",
        context: context,
        existingAccounts: []
      )
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .configuration(let message) = error else {
        throw ExpectationFailure(description: "configuration 오류가 아닙니다: \(error)")
      }
      try expect(message.contains(zshrc.path))
    }
    try expectEqual(try Data(contentsOf: URL(fileURLWithPath: existingSettingsPath)), existingSettings)
    try expect(!FileManager.default.fileExists(atPath: env.helperInstallPath))
    try expect(!FileManager.default.fileExists(atPath: existingSettingsPath + ".usager-backup"))
    let personalPath = ClaudeProfilePaths.settingsFilePath(
      configDir: ClaudeProfilePaths.standardizeConfigDir("~/claude-personal", homeDirectory: root.path)
    )
    try expect(!FileManager.default.fileExists(atPath: personalPath))
  }

  suite("Claude 멀티 프로필 가져오기")

  await test("importAccounts는 프로필별 계정을 반환하고 이미 등록된 configDir는 제외한다") {
    let root = temporaryDirectory("claude-import-profiles")
    let helperSource = try helperSourceFile(root)
    let zshrc = root.appendingPathComponent(".zshrc")
    writeFile(zshrc, Data("alias claude-personal='CLAUDE_CONFIG_DIR=\"$HOME/claude-personal\" claude'\n".utf8))
    let env = makeClaudeEnvironment(root, helperSource: helperSource, shellConfigPaths: [zshrc.path])
    let provider = ClaudeStatusLineProvider(environment: env)
    let context = ProviderContext(http: StubHTTPClient { _ in response(500) }, now: { fixedTestTimestamp() })
    let home = root.path
    let defaultDir = ClaudeProfilePaths.defaultConfigDir(homeDirectory: home)
    let personalDir = ClaudeProfilePaths.standardizeConfigDir("~/claude-personal", homeDirectory: home)

    let existing = [
      ProviderAccount(providerID: "claude", label: "기존 개인", options: ["configDir": "~/claude-personal"]),
      ProviderAccount(providerID: "other", label: "다른 provider", options: ["configDir": "~/.claude"]),
    ]
    let filtered = try await provider.importAccounts(
      from: "claude-statusline-setup",
      context: context,
      existingAccounts: existing
    )
    try expectEqual(filtered.map(\.suggestedLabel), ["Claude Code (claude)"])
    try expectEqual(filtered.first?.options["configDir"], defaultDir)
    try expect(FileManager.default.fileExists(atPath: ClaudeProfilePaths.settingsFilePath(configDir: personalDir)))

    let allImported = try await provider.importAccounts(
      from: "claude-statusline-setup",
      context: context,
      existingAccounts: []
    )
    try expectEqual(allImported.map(\.suggestedLabel), ["Claude Code (claude)", "Claude Code (claude-personal)"])
    try expectEqual(allImported.map { $0.options["configDir"] ?? "" }, [defaultDir, personalDir])
    try expect(allImported.allSatisfy { $0.credentials.isEmpty })

    let none = try await provider.importAccounts(
      from: "claude-statusline-setup",
      context: context,
      existingAccounts: [
        ProviderAccount(providerID: "claude", label: "기본", options: [:]),
        ProviderAccount(providerID: "claude", label: "개인", options: ["configDir": "~/claude-personal"]),
      ]
    )
    try expect(none.isEmpty)
  }

  suite("usager-statusline 헬퍼")

  await test("프로필 캐시에 쓰고 프로필별 delegate를 쓰며 레거시 delegate 폴백은 기본 프로필에만 적용한다") {
    let root = temporaryDirectory("statusline-helper")
    guard let builtHelper = locateBuiltStatusLineHelper() else {
      if ProcessInfo.processInfo.environment["USAGER_REQUIRE_STATUSLINE_HELPER"] == "1" {
        throw ExpectationFailure(description: "빌드된 usager-statusline 헬퍼를 찾지 못했습니다")
      }
      print("건너뜀: 빌드된 usager-statusline 헬퍼를 찾지 못해 헬퍼 테스트를 실행하지 않습니다")
      return
    }
    let helperDirectory = root.appendingPathComponent("bin", isDirectory: true)
    let helperBinary = helperDirectory.appendingPathComponent("usager-statusline")
    try FileManager.default.createDirectory(at: helperDirectory, withIntermediateDirectories: true)
    try FileManager.default.copyItem(at: URL(fileURLWithPath: builtHelper), to: helperBinary)
    let home = root.appendingPathComponent("home", isDirectory: true)
    try FileManager.default.createDirectory(at: home, withIntermediateDirectories: true)
    let cacheBase = root.appendingPathComponent("cache", isDirectory: true)
    let configDir = home.appendingPathComponent("claude-personal", isDirectory: true)
    let homePath = home.path
    let configDirPath = configDir.path
    let profileDelegatePath = ClaudeProfilePaths.delegateFilePath(
      helperInstallPath: helperBinary.path,
      configDir: configDirPath,
      homeDirectory: homePath
    )
    let legacyDelegatePath = ClaudeProfilePaths.legacyDelegateFilePath(helperInstallPath: helperBinary.path)
    writeFile(URL(fileURLWithPath: profileDelegatePath), Data("printf 'profile-delegate'\n".utf8))
    writeFile(URL(fileURLWithPath: legacyDelegatePath), Data("printf 'legacy-delegate'\n".utf8))
    let input = jsonData([
      "session_id": "helper-session",
      "model": ["display_name": "Opus"],
      "context_window": ["used_percentage": 12],
    ])
    let environment: [String: String] = [
      "HOME": homePath,
      "PATH": ProcessInfo.processInfo.environment["PATH"] ?? "/usr/bin:/bin",
      "CLAUDE_CONFIG_DIR": configDirPath,
      "USAGER_CLAUDE_STATUSLINE_DIR": cacheBase.path,
    ]

    let profileResult = try runStatusLineHelper(helperBinary.path, input: input, environment: environment)
    try expectEqual(profileResult.status, 0)
    try expectEqual(String(data: profileResult.output, encoding: .utf8), "profile-delegate")
    let cacheFile = ClaudeProfilePaths.cacheDirectory(
      base: cacheBase.path,
      configDir: configDirPath,
      homeDirectory: homePath
    ) + "/helper-session.json"
    try expect(FileManager.default.fileExists(atPath: cacheFile))
    try expect(!FileManager.default.fileExists(atPath: cacheBase.path + "/helper-session.json"))

    try FileManager.default.removeItem(atPath: profileDelegatePath)
    // 비기본 프로필은 프로필별 delegate가 없으면 레거시 delegate를 실행하지 않는다.
    let nonDefaultLegacyResult = try runStatusLineHelper(helperBinary.path, input: input, environment: environment)
    try expectEqual(nonDefaultLegacyResult.status, 0)
    try expectEqual(
      String(data: nonDefaultLegacyResult.output, encoding: .utf8)?
        .trimmingCharacters(in: .whitespacesAndNewlines),
      "Opus · ctx 12%"
    )

    // 기본 프로필은 레거시 delegate를 폴백으로 실행한다.
    var defaultEnvironment = environment
    defaultEnvironment["CLAUDE_CONFIG_DIR"] = homePath + "/.claude"
    let legacyResult = try runStatusLineHelper(helperBinary.path, input: input, environment: defaultEnvironment)
    try expectEqual(legacyResult.status, 0)
    try expectEqual(String(data: legacyResult.output, encoding: .utf8), "legacy-delegate")
  }
}

private func fixedTestTimestamp() -> Date {
  FlexibleISO8601.date(from: "2026-12-17T00:00:00Z")!
}

private func locateBuiltStatusLineHelper() -> String? {
  var candidates: [String] = []
  if let executableURL = Bundle.main.executableURL {
    candidates.append(executableURL.deletingLastPathComponent().appendingPathComponent("usager-statusline").path)
  }
  if let first = CommandLine.arguments.first, first.contains("/") {
    candidates.append((first as NSString).deletingLastPathComponent + "/usager-statusline")
  }
  return candidates.first { FileManager.default.isExecutableFile(atPath: $0) }
}

private func runStatusLineHelper(
  _ path: String,
  input: Data,
  environment: [String: String]
) throws -> (status: Int32, output: Data) {
  let process = Process()
  process.executableURL = URL(fileURLWithPath: path)
  process.environment = environment
  let stdinPipe = Pipe()
  let stdoutPipe = Pipe()
  process.standardInput = stdinPipe
  process.standardOutput = stdoutPipe
  process.standardError = FileHandle.nullDevice
  try process.run()
  if !input.isEmpty {
    stdinPipe.fileHandleForWriting.write(input)
  }
  try? stdinPipe.fileHandleForWriting.close()
  let output = stdoutPipe.fileHandleForReading.readDataToEndOfFile()
  process.waitUntilExit()
  return (process.terminationStatus, output)
}
