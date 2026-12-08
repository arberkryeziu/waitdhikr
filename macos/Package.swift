// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "WaitDhikr",
    platforms: [
        .macOS(.v14)
    ],
    products: [
        .executable(name: "WaitDhikr", targets: ["WaitDhikr"])
    ],
    targets: [
        .executableTarget(
            name: "WaitDhikr",
            path: "Sources/WaitDhikr"
        )
    ]
)
