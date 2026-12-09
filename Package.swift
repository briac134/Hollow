// swift-tools-version: 5.7
import PackageDescription
let package = Package(
    name: "Hollow",
    platforms: [.macOS(.v12)],
    products: [.executable(name: "Hollow", targets: ["Hollow"])],
    targets: [.executableTarget(name: "Hollow", path: "Sources/Hollow")]
)
