// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "MiniMonitor",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "MiniMonitor",
            path: "Sources/MiniMonitor",
            linkerSettings: [.linkedFramework("IOKit")]
        )
    ]
)
