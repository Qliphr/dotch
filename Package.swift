// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "Dotch",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "Dotch",
            path: "Sources/Dotch",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)
