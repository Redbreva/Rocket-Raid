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
    targets: [
        .target(
            name: "RocketRaidCore",
            path: "Sources/RocketRaidCore"
        ),
        .executableTarget(
            name: "RocketRaidApp",
            dependencies: ["RocketRaidCore"],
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
