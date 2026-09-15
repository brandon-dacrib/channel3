// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "BezelShared",
    platforms: [.iOS(.v18), .tvOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "BezelDomain", targets: ["BezelDomain"]),
        .library(name: "BezelAPI", targets: ["BezelAPI"]),
        .library(name: "EmulatorKit", targets: ["EmulatorKit"]),
        // Test-only fixture: a minimal libretro core the app never ships, built
        // as a dynamic library so EmulatorKitTests can dlopen it like a real
        // core to exercise the host's battery-SRAM plumbing.
        .library(name: "TestLibretroCore", type: .dynamic, targets: ["TestLibretroCore"])
    ],
    targets: [
        .target(name: "BezelDomain"),
        .target(
            name: "BezelAPI",
            dependencies: ["BezelDomain", "DNSResolverC"],
            linkerSettings: [.linkedLibrary("resolv")]
        ),
        .target(name: "DNSResolverC", publicHeadersPath: "include"),
        .target(name: "LibretroHostC", publicHeadersPath: "include"),
        .target(name: "EmulatorKit", dependencies: ["LibretroHostC"]),
        .target(name: "TestLibretroCore", path: "Sources/TestCoreC", publicHeadersPath: "include"),
        .testTarget(name: "BezelDomainTests", dependencies: ["BezelDomain"]),
        .testTarget(name: "BezelAPITests", dependencies: ["BezelAPI", "BezelDomain"]),
        .testTarget(name: "EmulatorKitTests", dependencies: ["EmulatorKit", "LibretroHostC", "TestLibretroCore"])
    ]
)
