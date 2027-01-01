import Foundation
import UsageCore
import UsageProviders

private func makeFakeHome(environment keychain: [String: Data] = [:], files: [String: Data] = [:]) -> (root: URL, env: LocalEnvironment) {
  let root = temporaryDirectory("adapter")
  for (relativePath, data) in files {
    writeFile(root.appendingPathComponent(relativePath), data)
  }
  let env = LocalEnvironment(
    homeDirectory: { root.path },
    userName: { "tester" },
    readFile: { path in try Data(contentsOf: URL(fileURLWithPath: path)) },
    readKeychainData: { query in
      let key = query.account.map { "\(query.service)|\($0)" } ?? query.service
      return keychain[key] ?? keychain[query.service]
    }
  )
  return (root, env)
}

private let fixedNow = FlexibleISO8601.date(from: "2026-12-17T00:00:00Z")!

func runProviderAdapterTests() async {
  suite("CodexProvider")
  let codexUsageBody: [String: Any] = [
    "plan_type": "pro",
    "rate_limit": [
      "primary_window": ["used_percent": 15, "reset_at": 1_735_401_600, "limit_window_seconds": 18_000],
      "secondary_window": ["used_percent": 5, "reset_at": 1_735_920_000, "limit_window_seconds": 604_800],
    ],
    "credits": ["has_credits": true, "unlimited": false, "balance": "9.99"],
  ]

  await test("auth.json을 읽어 wham usage를 조회한다") {
    let auth: [String: Any] = [
      "auth_mode": "chatgpt",
      "tokens": ["access_token": "codex-access", "refresh_token": "codex-refresh", "account_id": "acct-1"],
    ]
    let (_, env) = makeFakeHome(files: [".codex/auth.json": jsonData(auth)])
    let http = StubHTTPClient { _ in response(200, codexUsageBody) }
    let provider = CodexProvider(environment: env)
    let account = ProviderAccount(providerID: "codex", label: "기본", options: [:])
    let context = ProviderContext(http: http, now: { fixedNow })
    let result = try await provider.fetchUsage(for: account, credentials: AccountCredentials(), context: context)

    try expectEqual(result.planName, "Pro")
    try expectEqual(result.metrics.count, 3)
    try expect(result.metrics[0].isPrimary)
    let request = http.requests[0]
    try expectEqual(request.url.absoluteString, "https://chatgpt.com/backend-api/wham/usage")
    try expectEqual(request.headers["Authorization"], "Bearer codex-access")
    try expectEqual(request.headers["ChatGPT-Account-Id"], "acct-1")
    try expectEqual(request.headers["User-Agent"], "codex-cli")
  }

  await test("401은 codex login 재로그인 안내") {
    let auth: [String: Any] = ["tokens": ["access_token": "expired-token", "account_id": "acct-1"]]
    let (_, env) = makeFakeHome(files: [".codex/auth.json": jsonData(auth)])
    let http = StubHTTPClient { _ in response(401, ["detail": "Unauthorized"]) }
    let provider = CodexProvider(environment: env)
    let account = ProviderAccount(providerID: "codex", label: "기본", options: [:])
    let context = ProviderContext(http: http, now: { fixedNow })
    do {
      _ = try await provider.fetchUsage(for: account, credentials: AccountCredentials(), context: context)
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .authentication(let message) = error else {
        throw ExpectationFailure(description: "authentication 오류가 아닙니다: \(error)")
      }
      try expect(message.contains("codex login"))
      try expectEqual(http.requests.count, 1)
    }
  }

  await test("파일이 없으면 configuration 오류, API 키 로그인은 unsupported") {
    let (root, env) = makeFakeHome()
    let http = StubHTTPClient { _ in response(200, codexUsageBody) }
    let provider = CodexProvider(environment: env)
    let account = ProviderAccount(providerID: "codex", label: "기본", options: [:])
    let context = ProviderContext(http: http, now: { fixedNow })
    do {
      _ = try await provider.fetchUsage(for: account, credentials: AccountCredentials(), context: context)
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .configuration = error else {
        throw ExpectationFailure(description: "configuration 오류가 아닙니다: \(error)")
      }
    }

    writeFile(root.appendingPathComponent(".codex/auth.json"), jsonData(["auth_mode": "apikey", "OPENAI_API_KEY": "sk-fake"]))
    do {
      _ = try await provider.fetchUsage(for: account, credentials: AccountCredentials(), context: context)
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .unsupported = error else {
        throw ExpectationFailure(description: "unsupported 오류가 아닙니다: \(error)")
      }
      try expectEqual(http.requests.count, 0)
    }
  }

  await test("id_token에서 이메일을 읽어 라벨 제안") {
    func base64URL(_ text: String) -> String {
      Data(text.utf8).base64EncodedString()
        .replacingOccurrences(of: "+", with: "-")
        .replacingOccurrences(of: "/", with: "_")
        .replacingOccurrences(of: "=", with: "")
    }
    let idToken = base64URL("{\"alg\":\"none\"}") + "." + base64URL("{\"email\":\"dev@example.com\"}") + ".sig"
    let auth: [String: Any] = [
      "tokens": ["access_token": "codex-access", "account_id": "acct-1", "id_token": idToken],
    ]
    let (_, env) = makeFakeHome(files: [".codex/auth.json": jsonData(auth)])
    let provider = CodexProvider(environment: env)
    let http = StubHTTPClient { _ in response(200, codexUsageBody) }
    let imported = try await provider.importAccount(from: "codex-default", context: ProviderContext(http: http, now: { fixedNow }))
    try expectEqual(imported.suggestedLabel, "Codex dev@example.com")
    try expectEqual(imported.options["authFilePath"], "~/.codex/auth.json")
  }

  suite("OllamaCloudProvider")
  await test("balance API를 호출하고 크레딧 플랜을 파싱한다") {
    let body: [String: Any] = [
      "included": [
        "balance_usd": 72.5,
        "allowance_usd": 100,
        "period": ["from": "2026-09-15T09:30:00Z", "until": "2026-10-15T09:30:00Z"],
      ],
      "purchased": ["balance_usd": 25],
    ]
    let http = StubHTTPClient { _ in response(200, body) }
    let provider = OllamaCloudProvider()
    let account = ProviderAccount(providerID: "ollama-cloud", label: "기본")
    let context = ProviderContext(http: http, now: { fixedNow })
    let result = try await provider.fetchUsage(for: account, credentials: AccountCredentials(["apiKey": "ollama-key"]), context: context)
    try expectEqual(result.metrics.count, 2)
    try expectEqual(http.requests[0].url.absoluteString, "https://ollama.com/api/balance")
    try expectEqual(http.requests[0].headers["Authorization"], "Bearer ollama-key")
  }

  await test("429는 Retry-After를 보존한다") {
    let http = StubHTTPClient { _ in
      HTTPResponse(statusCode: 429, headers: ["Retry-After": "30"], body: Data("{\"error\":\"rate limit\"}".utf8))
    }
    let provider = OllamaCloudProvider()
    let account = ProviderAccount(providerID: "ollama-cloud", label: "기본")
    let context = ProviderContext(http: http, now: { fixedNow })
    do {
      _ = try await provider.fetchUsage(for: account, credentials: AccountCredentials(["apiKey": "k"]), context: context)
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .rateLimited(_, let retryAfter) = error else {
        throw ExpectationFailure(description: "rateLimited 오류가 아닙니다: \(error)")
      }
      try expectEqual(retryAfter ?? -1, 30)
    }
  }

  suite("OpenCodeGoProvider")
  await test("문서 경로가 404면 대체 경로로 폴백한다") {
    let body: [String: Any] = [
      "usage": [
        "rolling": ["status": "ok", "percent": 30, "resetsAt": "2026-11-21T15:00:00.000Z"],
        "weekly": ["status": "ok", "percent": 20, "resetsAt": "2026-11-23T00:00:00.000Z"],
        "monthly": ["status": "ok", "percent": 10, "resetsAt": "2026-12-01T00:00:00.000Z"],
      ],
    ]
    let (_, env) = makeFakeHome()
    let http = StubHTTPClient { request in
      if request.url.absoluteString.contains("/inference/go/v1/usage") {
        return response(404, ["error": "not found"])
      }
      if request.url.absoluteString.contains("/zen/go/v1/usage") {
        return response(200, body)
      }
      return response(500)
    }
    let provider = OpenCodeGoProvider(environment: env)
    let account = ProviderAccount(providerID: "opencode-go", label: "기본", options: ["organizationId": "wrk_1"])
    let context = ProviderContext(http: http, now: { fixedNow })
    let result = try await provider.fetchUsage(for: account, credentials: AccountCredentials(["apiKey": "oc_sk_test"]), context: context)

    try expectEqual(result.metrics.count, 3)
    try expectEqual(http.requests.count, 2)
    try expectEqual(http.requests[1].headers["Authorization"], "Bearer oc_sk_test")
    try expectEqual(http.requests[1].headers["x-opencode-org-id"], "wrk_1")
  }

  await test("403은 구독·권한 오류로 안내하고 폴백하지 않는다") {
    let (_, env) = makeFakeHome()
    let http = StubHTTPClient { _ in
      response(403, ["type": "error", "error": ["type": "EntitlementError", "message": "OpenCode Go subscription required."]])
    }
    let provider = OpenCodeGoProvider(environment: env)
    let account = ProviderAccount(providerID: "opencode-go", label: "기본")
    let context = ProviderContext(http: http, now: { fixedNow })
    do {
      _ = try await provider.fetchUsage(for: account, credentials: AccountCredentials(["apiKey": "k"]), context: context)
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .authentication(let message) = error else {
        throw ExpectationFailure(description: "authentication 오류가 아닙니다: \(error)")
      }
      try expect(message.contains("OpenCode Go"))
      try expectEqual(http.requests.count, 1)
    }
  }

  await test("레거시 auth.json에서 Go 키를 가져온다") {
    let auth: [String: Any] = ["opencode-go": ["type": "api", "key": "oc_sk_secret_value"]]
    let (_, env) = makeFakeHome(files: [".local/share/opencode/auth.json": jsonData(auth)])
    let provider = OpenCodeGoProvider(environment: env)
    let http = StubHTTPClient { _ in response(200) }
    let imported = try await provider.importAccount(from: "opencode-legacy-auth", context: ProviderContext(http: http, now: { fixedNow }))
    try expectEqual(imported.credentials["apiKey"], "oc_sk_secret_value")
    try expect(!imported.credentials.description.contains("oc_sk_secret_value"))
    try expect(!imported.suggestedLabel.contains("oc_sk_secret_value"))
  }

  suite("오류 메시지와 리디렉션 정책")
  await test("서버 오류 본문의 토큰 패턴을 가린다") {
    let http = StubHTTPClient { _ in
      HTTPResponse(
        statusCode: 500,
        body: Data("upstream rejected key sk-ant-oat-secret1234567890 and Bearer abcdefgh12345678".utf8)
      )
    }
    let provider = OllamaCloudProvider()
    let account = ProviderAccount(providerID: "ollama-cloud", label: "기본")
    let context = ProviderContext(http: http, now: { fixedNow })
    do {
      _ = try await provider.fetchUsage(for: account, credentials: AccountCredentials(["apiKey": "k"]), context: context)
      throw ExpectationFailure(description: "오류가 나야 합니다")
    } catch let error as UsageProviderError {
      guard case .server(_, let message) = error else {
        throw ExpectationFailure(description: "server 오류가 아닙니다: \(error)")
      }
      try expect(!message.contains("secret1234567890"), "토큰 값 노출: \(message)")
      try expect(!message.contains("abcdefgh12345678"), "Bearer 값 노출: \(message)")
      try expect(message.contains("[redacted]"), "가림 표시: \(message)")
    }
  }

  await test("같은 HTTPS 호스트만 리디렉션을 허용한다") {
    let base = URL(string: "https://api.example.com/v1/usage")!
    try expect(RedirectPolicy.isAllowedRedirect(from: base, to: URL(string: "https://api.example.com/v2/usage")!))
    try expect(!RedirectPolicy.isAllowedRedirect(from: base, to: URL(string: "http://api.example.com/v2/usage")!))
    try expect(!RedirectPolicy.isAllowedRedirect(from: base, to: URL(string: "https://evil.example.com/v2/usage")!))
    try expect(!RedirectPolicy.isAllowedRedirect(from: base, to: URL(string: "https://api.example.com:8443/v2/usage")!))
  }
}
