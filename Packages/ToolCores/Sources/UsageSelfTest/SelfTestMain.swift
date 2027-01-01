import Darwin
import Foundation
import UsageCore
import UsageProviders

@main
struct SelfTestMain {
  static func main() async {
    setvbuf(stdout, nil, _IONBF, 0)
    await runFormatterTests()
    await runProviderParserTests()
    await runProviderAdapterTests()
    await runClaudeStatusLineTests()
    await runServiceTests()
    await runAppStateAndWidgetTests()
    await runOptInKeychainTests()
    await runOptInSnapshotTests()
    exit(reporter.finish())
  }
}
