// swift-tools-version:6.0
import PackageDescription

let package = Package(
    name: "w1",
    platforms: [.macOS(.v13)],
    targets: [
        .executableTarget(
            name: "w1",
            path: "Sources/w1",
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(
            name: "w1Tests",
            dependencies: ["w1"],
            path: "Tests/w1Tests",
            swiftSettings: [.swiftLanguageMode(.v5)]
        )
    ]
)