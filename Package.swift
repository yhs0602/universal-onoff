// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "UniversalOnOff",
    platforms: [.macOS(.v13)],
    products: [.executable(name: "UniversalOnOff", targets: ["UniversalOnOff"])],
    targets: [
        .target(name: "UVCSettingsBridge", linkerSettings: [.linkedFramework("Foundation")]),
        .executableTarget(name: "UniversalOnOff", dependencies: ["UVCSettingsBridge"]),
        .testTarget(name: "UniversalOnOffTests", dependencies: ["UniversalOnOff"])
    ]
)
