// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "Romm5Shared",
    platforms: [.iOS(.v18), .tvOS(.v18), .macOS(.v15)],
    products: [
        .library(name: "Romm5Domain", targets: ["Romm5Domain"]),
        .library(name: "Romm5API", targets: ["Romm5API"]),
        .library(name: "EmulatorKit", targets: ["EmulatorKit"])
    ],
    targets: [
        .target(name: "Romm5Domain"),
        .target(
            name: "Romm5API",
            dependencies: ["Romm5Domain", "DNSResolverC"],
            linkerSettings: [.linkedLibrary("resolv")]
        ),
        .target(name: "DNSResolverC", publicHeadersPath: "include"),
        .target(name: "TestCoreC", publicHeadersPath: "include"),
        .target(name: "LibretroHostC", publicHeadersPath: "include"),
        .target(name: "EmulatorKit", dependencies: ["TestCoreC", "LibretroHostC"]),
        .testTarget(name: "Romm5DomainTests", dependencies: ["Romm5Domain"]),
        .testTarget(name: "Romm5APITests", dependencies: ["Romm5API", "Romm5Domain"]),
        .testTarget(name: "EmulatorKitTests", dependencies: ["EmulatorKit"])
    ]
)
