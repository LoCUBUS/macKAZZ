// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "macKAZZ",
    platforms: [.macOS("27.0")],
    products: [.executable(name: "macKAZZ", targets: ["macKAZZ"])],
    targets: [
        .target(name: "CatCore"),
        .executableTarget(name: "macKAZZ", dependencies: ["CatCore"]),
        .testTarget(name: "CatCoreTests", dependencies: ["CatCore"])
    ],
    swiftLanguageModes: [.v5]
)
