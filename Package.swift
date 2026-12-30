// swift-tools-version: 6.2
import PackageDescription

let swiftSettings: [SwiftSetting] = [
    .enableUpcomingFeature("NonisolatedNonsendingByDefault"),
    .enableUpcomingFeature("InferIsolatedConformances"),
    .enableUpcomingFeature("MemberImportVisibility"),
    .enableUpcomingFeature("ExistentialAny"),
]

let package = Package(
    name: "GhosttyKit",
    defaultLocalization: "en",
    platforms: [.macOS(.v14)],
    products: [
        .library(name: "GhosttyKit", targets: ["GhosttyKit"]),
        .library(name: "GhosttyTerminal", targets: ["GhosttyTerminal"]),
    ],
    targets: [
        .target(name: "DisplayLink"),
        .target(
            name: "GhosttyKit",
            dependencies: ["libghostty"],
            swiftSettings: swiftSettings,
            linkerSettings: [.linkedLibrary("c++"), .linkedFramework("Carbon")]
        ),
        .target(
            name: "GhosttyTerminal",
            dependencies: ["GhosttyKit", "DisplayLink"],
            resources: [
                .copy("Resources/Ghostty"),
                .copy("Resources/terminfo"),
                .process("Resources/Localization"),
            ],
            swiftSettings: swiftSettings
        ),
        .testTarget(name: "GhosttyKitTest", dependencies: ["GhosttyKit", "GhosttyTerminal"], swiftSettings: swiftSettings),
        // BEGIN managed binary
        .binaryTarget(name: "libghostty", path: "BinaryTarget/GhosttyKit.xcframework"),
        // END managed binary
    ],
    swiftLanguageModes: [.v6]
)
