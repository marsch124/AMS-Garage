// swift-tools-version: 5.9
// The rules of AMS Garage: what a vehicle, a due item, a visit and a tyre set are; when the next one is due,
// what a year cost; how two copies of the file become one.
// No screens here, so `swift test --package-path Core` runs anywhere in seconds.
// 🚨 Nothing real ever lives in this repository: every example, test and picture uses invented vehicles, dates and costs.
import PackageDescription

let package = Package(
    name: "GarageCore",
    defaultLocalization: "en",
    platforms: [.macOS(.v14), .iOS(.v17)],
    products: [.library(name: "GarageCore", targets: ["GarageCore"])],
    targets: [
        .target(name: "GarageCore"),
        .testTarget(name: "GarageCoreTests", dependencies: ["GarageCore"]),
    ]
)
