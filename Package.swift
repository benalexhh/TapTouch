// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TapTouch",
    platforms: [.macOS("27.0")],
    targets: [
        .target(name: "TapTouchCore"),
        .executableTarget(
            name: "TapTouch",
            dependencies: ["TapTouchCore"],
            // IOKit- und CGEvent-Callbacks; alles läuft auf dem Main-RunLoop.
            swiftSettings: [.swiftLanguageMode(.v5)]
        ),
        .testTarget(name: "TapTouchCoreTests", dependencies: ["TapTouchCore"]),
    ]
)
