// swift-tools-version: 5.9

import PackageDescription

let package = Package(
    name: "M5ThreadTester",
    platforms: [
        .macOS(.v13)
    ],
    dependencies: [
        .package(url: "https://github.com/apple/swift-atomics.git", from: "1.2.0")
    ],
    targets: [
        .executableTarget(
            name: "M5ThreadTester",
            dependencies: [
                .product(name: "Atomics", package: "swift-atomics")
            ],
            path: "Sources/M5ThreadTester"
        )
    ]
)
