// swift-tools-version:5.9
import PackageDescription

let package = Package(
    name: "Canaille",
    platforms: [.macOS(.v13)],
    targets: [.executableTarget(name: "Canaille", path: "Sources/Canaille")]
)
