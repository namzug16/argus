// swift-tools-version: 6.2

import PackageDescription

let strictConcurrency: [SwiftSetting] = [
    .enableUpcomingFeature("ExistentialAny"),
]

let package = Package(
    name: "argus",
    platforms: [.macOS(.v14)],
    products: [
        .executable(name: "argus", targets: ["argus"]),
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-argument-parser", from: "1.5.0"),
    ],
    targets: [
        .executableTarget(
            name: "argus",
            dependencies: [
                "ArgusCore",
                .product(name: "ArgumentParser", package: "swift-argument-parser"),
            ],
            swiftSettings: strictConcurrency),
        .target(
            name: "ArgusCore",
            swiftSettings: strictConcurrency + [.defaultIsolation(MainActor.self)]),
        // Deterministic SwiftUI app used by the E2E suite (bundled by scripts/build-fixture.sh).
        .executableTarget(
            name: "ArgusFixture",
            swiftSettings: strictConcurrency + [.defaultIsolation(MainActor.self)]),
        .testTarget(
            name: "ArgusCoreTests",
            dependencies: ["ArgusCore"],
            swiftSettings: strictConcurrency + [.defaultIsolation(MainActor.self)]),
    ])
