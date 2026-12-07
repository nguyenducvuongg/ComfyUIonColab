// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ComfyColab",
    defaultLocalization: "vi",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "ComfyColabCore",
            targets: ["ComfyColabCore"]
        ),
        .executable(
            name: "ComfyColab",
            targets: ["ComfyColab"]
        )
    ],
    dependencies: [],
    targets: [
        .target(
            name: "ComfyColabCore",
            dependencies: [],
            path: "Sources/ComfyColabCore"
        ),
        .executableTarget(
            name: "ComfyColab",
            dependencies: ["ComfyColabCore"],
            path: "Sources/ComfyColabApp",
            exclude: ["Resources"]
        ),
        .testTarget(
            name: "ComfyColabCoreTests",
            dependencies: ["ComfyColabCore"],
            path: "Tests/ComfyColabCoreTests"
        )
    ]
)
