// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "DaysLeftKit",
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [.library(name: "DaysLeftKit", targets: ["DaysLeftKit"])],
    targets: [
        .target(name: "DaysLeftKit"),
        .testTarget(name: "DaysLeftKitTests", dependencies: ["DaysLeftKit"]),
    ]
)
