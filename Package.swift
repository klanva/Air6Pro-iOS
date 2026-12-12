// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Air6Pro",
    defaultLocalization: "ru",
    platforms: [
        .iOS(.v18),
        .macOS(.v15)
    ],
    products: [
        .library(
            name: "BudsCore",
            targets: ["BudsCore"]
        )
    ],
    targets: [
        .target(
            name: "BudsCore",
            path: "Sources/BudsCore"
        ),
        .testTarget(
            name: "BudsCoreTests",
            dependencies: ["BudsCore"],
            path: "Tests/BudsCoreTests"
        )
    ]
)
