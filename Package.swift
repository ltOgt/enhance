// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "ENHANCE",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "ENHANCE",
            path: "Sources/ENHANCE"
        )
    ]
)
