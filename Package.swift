// swift-tools-version: 6.0
import PackageDescription

var products: [Product] = [
    .library(name: "TrailQueue", targets: ["TrailQueue"]),
    .executable(name: "trail-demo", targets: ["TrailQueueDemo"])
]
var targets: [Target] = [
    .target(name: "TrailQueue"),
    .executableTarget(name: "TrailQueueDemo", dependencies: ["TrailQueue"]),
    .testTarget(name: "TrailQueueTests", dependencies: ["TrailQueue"])
]

#if os(macOS)
products += [
    .library(name: "TrailQueueUI", targets: ["TrailQueueUI"]),
    .executable(name: "TrailQueueApp", targets: ["TrailQueueApp"])
]
targets += [
    .target(name: "TrailQueueUI", dependencies: ["TrailQueue"]),
    .executableTarget(name: "TrailQueueApp", dependencies: ["TrailQueueUI"])
]
#endif

let package = Package(
    name: "TrailQueue",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: products,
    targets: targets
)
