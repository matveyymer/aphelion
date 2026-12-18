// swift-tools-version: 5.9
import PackageDescription
let package = Package(
    name: "AphelionPhysics",
    platforms: [.macOS(.v12), .iOS(.v17)],
    products: [.library(name: "AphelionPhysics", targets: ["AphelionPhysics"])],
    targets: [
        .target(name: "AphelionPhysics", path: "Core"),
        .testTarget(name: "AphelionPhysicsTests", dependencies: ["AphelionPhysics"], path: "Tests", exclude: ["Fixtures"])
    ]
)
