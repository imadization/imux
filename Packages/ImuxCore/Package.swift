// swift-tools-version: 6.2
// ImuxCore: the timer model, its storage and the provider protocols. It has no UI code and
// depends only on Foundation, so `swift test` runs it anywhere.
// ImuxStore: the shared store in the App Group container (SwiftData), which the app and the
// widget both read and write. The ImuxCore product carries both.

import PackageDescription

let package = Package(
    name: "ImuxCore",
    platforms: [.macOS(.v26)],
    products: [
        .library(name: "ImuxCore", targets: ["ImuxCore", "ImuxStore"]),
    ],
    targets: [
        .target(name: "ImuxCore"),
        .target(name: "ImuxStore", dependencies: ["ImuxCore"]),
        .testTarget(name: "ImuxCoreTests", dependencies: ["ImuxCore"]),
        .testTarget(name: "ImuxStoreTests", dependencies: ["ImuxStore"]),
    ]
)
