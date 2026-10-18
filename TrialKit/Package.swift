// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "TrialKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "TrialKit", targets: ["TrialKit"])],
    targets: [
        .target(name: "TrialKit"),
        .testTarget(name: "TrialKitTests", dependencies: ["TrialKit"]),
    ]
)
