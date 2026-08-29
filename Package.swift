// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "NetworkInspectorKit",
    platforms: [
        .iOS(.v15),
        .macOS(.v12)
    ],
    products: [
        .library(name: "NetworkInspectorKit", targets: ["NetworkInspectorKit"]),
        .executable(name: "NetworkInspectorExampleApp", targets: ["NetworkInspectorExampleApp"])
    ],
    targets: [
        .target(name: "NetworkInspectorKit"),
        .executableTarget(
            name: "NetworkInspectorExampleApp",
            dependencies: ["NetworkInspectorKit"],
            path: "ExampleApp",
            exclude: ["project.yml", "NetworkInspectorExampleApp.xcodeproj"]
        ),
        .testTarget(
            name: "NetworkInspectorKitTests",
            dependencies: ["NetworkInspectorKit"]
        )
    ]
)
