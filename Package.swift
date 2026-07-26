// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "screen-cleaner",
    platforms: [.macOS(.v13)],
    targets: [
        .target(
            name: "ScreenCleanerCore"
        ),
        .executableTarget(
            name: "screen-cleaner",
            dependencies: ["ScreenCleanerCore"]
        ),
        .testTarget(
            name: "ScreenCleanerCoreTests",
            dependencies: ["ScreenCleanerCore"]
        ),
    ]
)
