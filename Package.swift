// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "Slot",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(name: "Slot", targets: ["Slot"])
    ],
    targets: [
        .executableTarget(
            name: "Slot",
            path: "Sources/Slot"
        ),
        .testTarget(
            name: "SlotTests",
            dependencies: ["Slot"],
            path: "Tests/SlotTests"
        )
    ]
)
