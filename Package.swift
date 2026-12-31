// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DockMeo",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .library(
            name: "DockMeoCore",
            targets: ["DockMeoCore"]
        ),
        .executable(
            name: "DockMeo",
            targets: ["DockMeoApp"]
        )
    ],
    targets: [
        .target(
            name: "DockMeoCore",
            path: "Sources/DockMeoCore",
            resources: [
                .copy("Resources/Sprites")
            ],
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("CoreGraphics"),
                .linkedFramework("CoreText")
            ]
        ),
        .executableTarget(
            name: "DockMeoApp",
            dependencies: ["DockMeoCore"],
            path: "Sources/DockMeoApp",
            linkerSettings: [
                .linkedFramework("AppKit"),
                .linkedFramework("SwiftUI"),
                .linkedFramework("Carbon"),
                .linkedFramework("QuartzCore"),
                .linkedFramework("ServiceManagement")
            ]
        ),
        .testTarget(
            name: "DockMeoCoreTests",
            dependencies: ["DockMeoCore"],
            path: "Tests/DockMeoCoreTests"
        )
    ]
)
