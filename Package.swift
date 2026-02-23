// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "FlowTab",
    platforms: [
        .macOS(.v13)
    ],
    targets: [
        .executableTarget(
            name: "FlowTab",
            path: "Sources/FlowTab",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("ApplicationServices"),
            ]
        )
    ]
)
