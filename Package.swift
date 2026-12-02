// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "FineTune",
    platforms: [
        .iOS(.v18),
    ],
    products: [
        .library(name: "FineTune", targets: ["FineTune"]),
    ],
    targets: [
        .target(
            name: "FineTune",
            path: "Sources/FineTune",
            resources: [.process("Resources")]
        ),
        .testTarget(
            name: "FineTuneTests",
            dependencies: ["FineTune"],
            path: "Tests/FineTuneTests"
        ),
    ],
    swiftLanguageModes: [.v5]
)
