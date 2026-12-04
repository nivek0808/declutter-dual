// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "UnstuffCore",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(name: "UnstuffCore", targets: ["UnstuffCore"])
    ],
    targets: [
        .target(
            name: "UnstuffCore",
            path: "Sources/UnstuffCore"
        ),
        .testTarget(
            name: "UnstuffCoreTests",
            dependencies: ["UnstuffCore"],
            path: "Tests/UnstuffCoreTests"
        )
    ]
)
