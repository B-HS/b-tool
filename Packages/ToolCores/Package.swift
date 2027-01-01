// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "ToolCores",
    defaultLocalization: "ko",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "SwitcherKit", targets: ["SwitcherKit"]),
        .library(name: "WindowServerKit", targets: ["WindowServerKit"]),
        .library(name: "LockKit", targets: ["LockKit"]),
        .library(name: "DisplayKit", targets: ["DisplayKit", "RotationBridge"]),
        .library(name: "UsagePanel", targets: ["UsageCore", "UsageProviders", "UsagePanel"]),
        .executable(name: "usager-statusline", targets: ["UsageStatusLine"]),
    ],
    targets: [
        .target(name: "SwitcherKit"),
        .target(name: "WindowServerKit", dependencies: ["SwitcherKit"]),
        .target(name: "LockKit", swiftSettings: [.swiftLanguageMode(.v5)]),
        .target(name: "DisplayKit"),
        .target(name: "RotationBridge", publicHeadersPath: "include"),
        .target(name: "UsageCore", swiftSettings: [.swiftLanguageMode(.v5)]),
        .target(name: "UsageProviders", dependencies: ["UsageCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
        .target(name: "UsagePanel", dependencies: ["UsageCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
        .executableTarget(name: "UsageStatusLine", dependencies: ["UsageCore"], swiftSettings: [.swiftLanguageMode(.v5)]),
        .executableTarget(
            name: "UsageSelfTest",
            dependencies: ["UsageCore", "UsageProviders", "UsagePanel"],
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(name: "SwitcherKitTests", dependencies: ["SwitcherKit"]),
        .testTarget(name: "LockKitTests", dependencies: ["LockKit"], swiftSettings: [.swiftLanguageMode(.v5)]),
        .testTarget(name: "DisplayKitTests", dependencies: ["DisplayKit"]),
    ]
)
