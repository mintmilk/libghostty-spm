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
        .binaryTarget(name: "libghostty", url: "https://github.com/mintmilk/libghostty-spm/releases/download/xcframework-96e0008d8cd8-0-4779c4da8c98/GhosttyKit.xcframework.zip", checksum: "4779c4da8c9837d7c9d6bc006630a75c1a5cd7c70b18596863453cd5fe0e51d1"),
        // END managed binary
    ],
    swiftLanguageModes: [.v6]
)
