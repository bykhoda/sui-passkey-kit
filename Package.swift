// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "SuiPasskeyKit",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
        .visionOS(.v1),
    ],
    targets: [
        .target(name: "SuiFoundation"),
        .target(
            name: "SuiPasskeyTestSupport",
            dependencies: ["SuiFoundation"],
            path: "Tests/SuiPasskeyTestSupport",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "SuiFoundationTests",
            dependencies: ["SuiFoundation", "SuiPasskeyTestSupport"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
