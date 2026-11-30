// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Sortie",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(name: "SortieCore", targets: ["SortieCore"]),
        .executable(name: "SortieApp", targets: ["SortieApp"])
    ],
    targets: [
        .target(
            name: "SortieCore",
            path: "Sources/SortieCore"
        ),
        .executableTarget(
            name: "SortieApp",
            dependencies: ["SortieCore"],
            path: "Sources/SortieApp",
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
            name: "SortieCoreTests",
            dependencies: ["SortieCore"],
            path: "Tests/SortieCoreTests"
        )
    ]
)
