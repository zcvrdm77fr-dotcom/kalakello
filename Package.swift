// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FastFishingCore",
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "Kalakello", path: "Kalakello/Core"),
        .testTarget(name: "KalakelloTests", dependencies: ["Kalakello"], path: "KalakelloTests")
    ]
)
