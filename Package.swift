// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "GamepadBattery",
    platforms: [
        .macOS(.v13)
    ],
    products: [
        .executable(
            name: "GamepadBattery",
            targets: ["GamepadBattery"]
        ),
    ],
    targets: [
        .target(
            name: "GamepadBatteryCore",
            path: "Sources/GamepadBatteryCore"
        ),
        .executableTarget(
            name: "GamepadBattery",
            dependencies: ["GamepadBatteryCore"],
            path: "Sources/GamepadBattery"
        ),
        .testTarget(
            name: "GamepadBatteryCoreTests",
            dependencies: ["GamepadBatteryCore"],
            path: "Tests/GamepadBatteryCoreTests"
        ),
    ]
)
