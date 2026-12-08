// swift-tools-version: 6.0
import PackageDescription

let package = Package(
    name: "ImageFilterKit",
    platforms: [.iOS("27.0")],
    products: [.library(name: "ImageFilterKit", targets: ["ImageFilterKit"])],
    targets: [.target(name: "ImageFilterKit")]
)
