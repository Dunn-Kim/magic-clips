// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "MagicClip",
    // @Observable이 macOS 14부터라 그 아래로는 내리지 않는다. Info.plist의 LSMinimumSystemVersion(scripts/bundle.sh)과 맞춘다.
    platforms: [.macOS(.v14)],
    targets: [
        .target(name: "MagicClipCore"),
        .executableTarget(name: "MagicClip", dependencies: ["MagicClipCore"]),
        .testTarget(
            name: "MagicClipCoreTests",
            dependencies: ["MagicClipCore"],
            resources: [.copy("Fixtures")]
        ),
    ]
)
