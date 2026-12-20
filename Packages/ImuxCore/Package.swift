// swift-tools-version: 6.2
// ImuxCore: the timer model, its storage and the provider protocols.
// It has no UI code and depends only on Foundation, so `swift test` runs it anywhere.

import PackageDescription

let package = Package(
    name: "ImuxCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "ImuxCore", targets: ["ImuxCore"]),
    ],
    targets: [
        .target(name: "ImuxCore"),
        .testTarget(name: "ImuxCoreTests", dependencies: ["ImuxCore"]),
    ]
)
