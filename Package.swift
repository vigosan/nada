// swift-tools-version: 6.2
import PackageDescription

let package = Package(
    name: "Nada",
    platforms: [.macOS("15.4")],
    dependencies: [
        .package(url: "https://github.com/sparkle-project/Sparkle", from: "2.6.0"),
    ],
    targets: [
        .target(name: "NadaCore"),
        .executableTarget(
            name: "Nada",
            dependencies: ["NadaCore", .product(name: "Sparkle", package: "Sparkle")],
            swiftSettings: [.defaultIsolation(MainActor.self)]
        ),
        .testTarget(name: "NadaCoreTests", dependencies: ["NadaCore"]),
        .testTarget(name: "NadaTests", dependencies: ["Nada", "NadaCore"], swiftSettings: [.defaultIsolation(MainActor.self)]),
    ]
)
