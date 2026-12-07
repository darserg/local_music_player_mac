// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "GlassPlayer",
    platforms: [.macOS(.v26)],
    targets: [
        .executableTarget(
            name: "GlassPlayer",
            path: "Sources/GlassPlayer"
        )
    ],
    // Swift 5 language mode keeps strict-concurrency diagnostics as warnings.
    swiftLanguageModes: [.v5]
)
