// swift-tools-version: 5.10
import PackageDescription

let package = Package(
    name: "Navigator",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Navigator",
            path: "Sources/Navigator"
        )
    ]
)
