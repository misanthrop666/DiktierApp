// swift-tools-version: 5.9
import PackageDescription

let package = Package(
    name: "DiktierApp",
    platforms: [.macOS(.v14)],
    targets: [
        .executableTarget(
            name: "DiktierApp",
            path: "Sources/DiktierApp",
            linkerSettings: [
                .linkedFramework("ServiceManagement")
            ]
        )
    ]
)
