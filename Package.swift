// swift-tools-version: 6.0

import PackageDescription

let package = Package(
    name: "SuiPasskeyKit",
    platforms: [
        .iOS(.v16),
        .macOS(.v13),
        .visionOS(.v1),
    ],
    products: [
        .library(name: "SuiPasskeyKit", targets: ["SuiPasskeyKit"]),
    ],
    targets: [
        .target(name: "SuiFoundation"),
        .target(
            name: "SuiPasskeyCore",
            dependencies: ["SuiFoundation"]
        ),
        .target(
            name: "SuiPasskeyKit",
            dependencies: ["SuiFoundation", "SuiPasskeyCore"]
        ),
        .target(
            name: "SuiPasskeyTestSupport",
            dependencies: ["SuiFoundation", "SuiPasskeyKit"],
            path: "Tests/SuiPasskeyTestSupport",
            resources: [.process("Fixtures")]
        ),
        .testTarget(
            name: "SuiFoundationTests",
            dependencies: ["SuiFoundation", "SuiPasskeyTestSupport"]
        ),
        .testTarget(
            name: "SuiPasskeyCoreTests",
            dependencies: ["SuiPasskeyCore", "SuiPasskeyTestSupport"]
        ),
        .testTarget(
            name: "SuiPasskeyKitTests",
            dependencies: ["SuiPasskeyKit", "SuiPasskeyTestSupport"]
        ),
        .testTarget(
            name: "SuiPasskeyIntegrationTests",
            dependencies: ["SuiFoundation", "SuiPasskeyKit", "SuiPasskeyTestSupport"]
        ),
    ],
    swiftLanguageModes: [.v6]
)
