import Foundation
import UsageCore
import UsageProviders

/// 실제 로그인 Keychain에 임시 항목을 만들고 지우는 선택 실행 테스트.
/// `USAGER_KEYCHAIN_SELFTEST=1 swift run UsagerSelfTest`로만 실행한다.
func runOptInKeychainTests() async {
  guard ProcessInfo.processInfo.environment["USAGER_KEYCHAIN_SELFTEST"] == "1" else { return }
  suite("KeychainCredentialStore (opt-in)")
  await test("임시 서비스에 저장·갱신·삭제 왕복") {
    let service = "net.gumyo.usager.selftest-\(UUID().uuidString)"
    let store = KeychainCredentialStore(service: service)
    let accountID = AccountID()
    let accountID2 = AccountID()
    defer {
      try? store.deleteCredentials(for: accountID)
      try? store.deleteCredentials(for: accountID2)
    }

    let initial = try store.loadCredentials(for: accountID)
    try expect(initial.isEmpty)

    try store.saveCredentials(AccountCredentials(["apiKey": "dummy-selftest-1", "other": "value"]), for: accountID)
    let loaded = try store.loadCredentials(for: accountID)
    try expectEqual(loaded["apiKey"], "dummy-selftest-1")
    try expectEqual(loaded["other"], "value")

    try store.saveCredentials(AccountCredentials(["apiKey": "dummy-selftest-2"]), for: accountID)
    let updated = try store.loadCredentials(for: accountID)
    try expectEqual(updated["apiKey"], "dummy-selftest-2")
    try expect(updated["other"] == nil)

    try store.saveCredentials(AccountCredentials(["apiKey": "second-account"]), for: accountID2)
    try expectEqual(try store.loadCredentials(for: accountID2)["apiKey"], "second-account")

    try store.deleteCredentials(for: accountID)
    let deleted = try store.loadCredentials(for: accountID)
    try expect(deleted.isEmpty)
    try store.deleteCredentials(for: accountID)
    try expectEqual(try store.loadCredentials(for: accountID2)["apiKey"], "second-account")
  }
}
