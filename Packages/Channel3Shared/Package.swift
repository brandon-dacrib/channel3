// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Channel3Shared",
    platforms: [.iOS(.v18), .tvOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "Channel3Domain", targets: ["Channel3Domain"]),
        .library(name: "Channel3API", targets: ["Channel3API"]),
        .library(name: "EmulatorKit", targets: ["EmulatorKit"]),
        // Test-only fixture: a minimal libretro core the app never ships, built
        // as a dynamic library so EmulatorKitTests can dlopen it like a real
        // core to exercise the host's battery-SRAM plumbing.
        .library(name: "TestLibretroCore", type: .dynamic, targets: ["TestLibretroCore"])
    ],
    targets: [
        .target(name: "Channel3Domain"),
        .target(
            name: "Channel3API",
            dependencies: ["Channel3Domain", "DNSResolverC"],
            linkerSettings: [.linkedLibrary("resolv")]
        ),
        .target(name: "DNSResolverC", publicHeadersPath: "include"),
        .target(name: "LibretroHostC", publicHeadersPath: "include"),
        .target(name: "EmulatorKit", dependencies: ["LibretroHostC"]),
        .target(name: "TestLibretroCore", path: "Sources/TestCoreC", publicHeadersPath: "include"),
        .testTarget(name: "Channel3DomainTests", dependencies: ["Channel3Domain"]),
        .testTarget(name: "Channel3APITests", dependencies: ["Channel3API", "Channel3Domain"]),
        .testTarget(name: "EmulatorKitTests", dependencies: ["EmulatorKit", "LibretroHostC", "TestLibretroCore"])
    ]
)
