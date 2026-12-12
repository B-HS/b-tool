import Foundation

enum AppLaunchContext: Equatable {
    case application
    case testHost

    private static let testHostEnvironmentKeys = ["XCTestConfigurationFilePath", "XCTestBundlePath", "XCTestSessionIdentifier"]

    static var current: AppLaunchContext {
        AppLaunchContext(environment: ProcessInfo.processInfo.environment)
    }

    init(environment: [String: String]) {
        self = Self.testHostEnvironmentKeys.contains { environment[$0] != nil } ? .testHost : .application
    }
}
