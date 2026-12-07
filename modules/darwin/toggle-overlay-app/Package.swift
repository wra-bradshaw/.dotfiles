// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "toggle-overlay-app",
    platforms: [
        .macOS(.v14),
    ],
    products: [
        .library(
            name: "OverlayAppCore",
            targets: ["OverlayAppCore"]
        ),
        .executable(
            name: "toggle-overlay-app",
            targets: ["toggle-overlay-app"]
        ),
    ],
    targets: [
        .target(
            name: "OverlayAppCore",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("ApplicationServices"),
                .linkedFramework("CoreGraphics"),
            ]
        ),
        .executableTarget(
            name: "toggle-overlay-app",
            dependencies: ["OverlayAppCore"]
        ),
        .testTarget(
            name: "OverlayAppCoreTests",
            dependencies: ["OverlayAppCore"]
        ),
    ]
)
