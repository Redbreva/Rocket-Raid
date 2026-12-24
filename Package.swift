// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "RocketRaid",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "RocketRaidCore", targets: ["RocketRaidCore"]),
        .executable(name: "RocketRaidApp", targets: ["RocketRaidApp"])
    ],
    dependencies: [
        .package(url: "https://github.com/Redbreva/BBCGameKit.git", from: "1.3.0")
    ],
    targets: [
        .target(
            name: "RocketRaidCore",
            dependencies: [.product(name: "BBCHighScores", package: "BBCGameKit")],
            path: "Sources/RocketRaidCore"
        ),
        .executableTarget(
            name: "RocketRaidApp",
            dependencies: [
                "RocketRaidCore",
                .product(name: "BBCController", package: "BBCGameKit"),
                .product(name: "BBCFrame", package: "BBCGameKit"),
                .product(name: "BBCAppShell", package: "BBCGameKit")
            ],
            path: "Sources/RocketRaidApp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("Metal"),
                .linkedFramework("MetalKit"),
                .linkedFramework("AVFoundation"),
                .linkedFramework("GameController"),
                .linkedFramework("CoreHaptics")
            ]
        ),
        .testTarget(
            name: "RocketRaidCoreTests",
            dependencies: ["RocketRaidCore"],
            path: "Tests/RocketRaidCoreTests"
        )
    ]
)
