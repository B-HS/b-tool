// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GestureKit",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "GestureCore", targets: ["GestureCore"]),
        .library(name: "GestureEngine", targets: ["GestureEngine"]),
    ],
    targets: [
        .target(name: "GestureCore"),
        .target(name: "GestureEngine", dependencies: ["GestureCore"]),
        .testTarget(name: "GestureCoreTests", dependencies: ["GestureCore"]),
        .testTarget(
            name: "GestureEngineTests",
            dependencies: ["GestureEngine", "GestureCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
