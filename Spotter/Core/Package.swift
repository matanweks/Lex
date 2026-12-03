// swift-tools-version:5.10
import PackageDescription

// Spotter's logic, with no UI: the Hevy client, the exercise catalog, today's plan, the workout
// session and its summary. The iPhone app in ../Spotter.xcodeproj uses it; `swift test` runs the
// tests on the Mac.
let package = Package(
    name: "SpotterCore",
    // The app itself sets iOS 26.
    platforms: [.iOS(.v17), .macOS(.v14)],
    products: [
        .library(name: "SpotterCore", targets: ["SpotterCore"]),
    ],
    targets: [
        .target(name: "SpotterCore", resources: [.copy("Resources/catalog.json")]),
        .testTarget(name: "SpotterCoreTests", dependencies: ["SpotterCore"], resources: [.copy("Fixtures")]),
    ]
)
